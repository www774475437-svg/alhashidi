#!/bin/bash
# inside the runner, with the pretend phone already open
set -x
adb wait-for-device; adb root; sleep 4; adb wait-for-device
adb shell "setprop persist.sys.locale ar-AE; setprop ctl.restart zygote"; sleep 25
adb wait-for-device; until [ "$(adb shell getprop sys.boot_completed | tr -d '\r')" = 1 ]; do sleep 2; done; sleep 15
adb shell wm size 720x1520; adb shell wm density 280
for a in window_animation_scale transition_animation_scale animator_duration_scale; do adb shell settings put global $a ${SLOW:-1}; done
adb shell settings put system show_touches 1
adb shell settings put secure show_ime_with_hard_keyboard 1
adb shell settings put global heads_up_notifications_enabled 0
adb shell settings put system screen_off_timeout 1800000
adb shell settings put secure autofill_service null
adb shell settings put global sysui_demo_allowed 1
for a in "enter" "clock -e hhmm 0930" "battery -e level 90 -e plugged false" "network -e wifi show -e level 4 -e fully true" "network -e mobile hide" "notifications -e visible false"; do adb shell am broadcast -a com.android.systemui.demo -e command $a >/dev/null; done
for i in 8799 8798; do adb reverse tcp:$i tcp:$i; done
adb push "film/أربعون حديثا في التوحيد.pdf" /sdcard/Download/ | tail -1
adb shell content call --uri content://media/ --method scan_volume --arg external_primary
adb install -r -g build/app/outputs/flutter-apk/app-profile.apk | tail -1
mkdir -p film/out
timeout -k 20 1000 flutter drive --profile --use-application-binary=build/app/outputs/flutter-apk/app-profile.apk --target=lib/film_main.dart --driver=test_driver/film.dart --no-pub 2>&1 | tee film/out/log.txt | tail -120
timeout 30 adb logcat -d | grep -iE "flutter|FATAL" | tail -60 > film/out/logcat.txt
ls -la film/out
exit 0
