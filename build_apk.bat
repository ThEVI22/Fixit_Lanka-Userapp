@echo off
echo "Starting build..." > build_log.txt
echo "Running flutter clean..." >> build_log.txt
call flutter clean >> build_log.txt 2>&1
echo "Clean done." >> build_log.txt
echo "Running flutter pub get..." >> build_log.txt
call flutter pub get >> build_log.txt 2>&1
echo "Pub get done." >> build_log.txt
echo "Running flutter build apk..." >> build_log.txt
call flutter build apk >> build_log.txt 2>&1
echo "Build done." >> build_log.txt
