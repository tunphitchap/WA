#!/bin/bash
export WebP_PATH_SH=/u01/oracle/DB1RP/WP/
export WebP_PATH_LOG=/u01/oracle/DB1RP/WP/logs/
export WebP_MAIL="radmin@3bbmail.com 3bb-alert@3bbmail.com pitipong.j@jasmine.com"
#####Comment under line when normal Case.
export _DATE=$(date +%d%m%Y)

export _NAME=$(date +%Y%m)
export _LOGF=${WebP_PATH_LOG}tf_file_${_NAME}.log
export _FILE_PATH="/backup/expdp/arch199"
#####Transfer File Webalert to ODA server #####
echo "++++++++++++++++++++++++++++++++++++++++++++++++++++"
echo "#DESC_ Start Check Transfer  BCS_WA_${_DATE}.txt  , BCS_WA_SUM_${_DATE}.txt  at $(date +"%d-%m-%Y %H:%M:%S") "
echo "++++++++++++++++++++++++++++++++++++++++++++++++++++"

if [ -f ${_FILE_PATH}/BCS_WA_${_DATE}.txt ]; then

    echo "#DESC_ Get file WA Success ${_FILE_PATH}/BCS_WA_${_DATE}.txt "

else

    cd ${_FILE_PATH}
    ftp -nv 10.11.52.186 <<! 2>&1 >$_LOGF
user wa3bb  3bbwa
bin
cd /software/credit/output/Test/webalert
get BCS_WA_${_DATE}.txt
bye
!

    echo "#DESC_ Retry Get file WA Success ${_FILE_PATH}/BCS_WA_${_DATE}.txt"

fi

echo "++++++++++++++++++++++++++++++++++++++++++++++++++++"
echo "#DESC_ End Check Transfer at $(date +"%d-%m-%Y %H:%M:%S") "
echo "++++++++++++++++++++++++++++++++++++++++++++++++++++"

mailx -s "RADIUS_SCRIPTS : Web_Push:Check Transfer file BCS_WA_${_DATE}.txt to ODA $(date +%D)" ${WebP_MAIL} <${WebP_PATH_LOG}m_tf_bcs.log

unset _MAIL
unset _DATE
unset _LOGF
unset _NAME
unset _FILE_PATH

You have new mail in /var/spool/mail/oracle
