#!/bin/bash

killall -q firefox
killall -q swayidle
killall -q imv-wayland

export XDG_RUNTIME_DIR=/run/user/1000
export WAYLAND_DISPLAY="wayland-0" 

firefox --kiosk "http://openhab.local.lan/habpanel/index.html#/view/test" &
swayidle timeout 30 'imv-wayland -f -s full -t 10 $HOME/Pictures/*' resume 'killall imv-wayland' &