set sh1 to "launchctl unload -w /Library/LaunchDaemons/io.github.qiu233333.QiuDesk_service.plist;"
set sh2 to "/bin/rm /Library/LaunchDaemons/io.github.qiu233333.QiuDesk_service.plist;"
set sh3 to "/bin/rm /Library/LaunchAgents/io.github.qiu233333.QiuDesk_server.plist;"

set sh to sh1 & sh2 & sh3
do shell script sh with prompt "QiuDesk wants to unload daemon" with administrator privileges
