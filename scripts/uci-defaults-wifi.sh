#!/bin/sh
# ==============================================================================
# Jio Airfiber 5G WAN For OpenWrt — First-Boot Wi-Fi Setup (uci-defaults)
# Enables 2.4GHz, 5GHz (and 6GHz if present) Wi-Fi on first boot with
# multicast-to-unicast DHCP fix across MediaTek & Qualcomm routers.
# ==============================================================================

WIFI_SSID="OpenWrt-Jio5G"
WIFI_KEY="12345678"

[ ! -f /etc/config/wireless ] && /sbin/wifi config 2>/dev/null || true

if [ -f /etc/config/wireless ]; then
    for radio in $(uci show wireless 2>/dev/null | sed -n 's/^wireless\.\([^.=]*\)=wifi-device$/\1/p'); do
        BAND="$(uci -q get wireless."$radio".band || echo "")"
        HWMODE="$(uci -q get wireless."$radio".hwmode || echo "")"
        CUR_HTMODE="$(uci -q get wireless."$radio".htmode || echo "")"

        uci set wireless."$radio".country='IN'
        uci set wireless."$radio".disabled='0'

        if [ "$BAND" = "6g" ]; then
            # 6GHz requires HE/EHT htmode (never HT20)
            case "$CUR_HTMODE" in
                EHT*|HE*) ;;
                *) uci set wireless."$radio".htmode='HE80' ;;
            esac
            uci set wireless."$radio".channel='auto'
        elif [ "$BAND" = "5g" ] || echo "$HWMODE" | grep -q "11a"; then
            # Respect Wi-Fi 5 (VHT) vs Wi-Fi 6/7 (HE/EHT) hardware capability
            case "$CUR_HTMODE" in
                EHT*|HE*) uci set wireless."$radio".htmode='HE80' ;;
                VHT*)     uci set wireless."$radio".htmode='VHT80' ;;
                *)        uci set wireless."$radio".htmode='HE80' ;;
            esac
            uci set wireless."$radio".channel='36'
        else
            uci set wireless."$radio".htmode='HT20'
            uci set wireless."$radio".channel='auto'
        fi
    done

    for iface in $(uci show wireless 2>/dev/null | sed -n 's/^wireless\.\([^.=]*\)=wifi-iface$/\1/p'); do
        DEV="$(uci -q get wireless."$iface".device || echo "")"
        DEV_BAND=""
        [ -n "$DEV" ] && DEV_BAND="$(uci -q get wireless."$DEV".band || echo "")"

        uci set wireless."$iface".disabled='0'
        uci set wireless."$iface".network='lan'
        uci set wireless."$iface".ssid="$WIFI_SSID"
        if [ "$DEV_BAND" = "6g" ]; then
            # 6GHz mandates WPA3-SAE + MFP
            uci set wireless."$iface".encryption='sae'
            uci set wireless."$iface".ieee80211w='2'
        else
            uci set wireless."$iface".encryption='psk2'
        fi
        uci set wireless."$iface".key="$WIFI_KEY"
        uci set wireless."$iface".multicast_to_unicast='0'
    done

    uci commit wireless
fi

exit 0
