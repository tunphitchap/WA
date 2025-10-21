#!/bin/sh

echo "---------------------------------------"
echo "#DESC_ Start at $(date '+%D %H:%M:%S')"
echo "---------------------------------------"

#export ORACLE_HOME=/software/app/oracle/product/11.2.0.4/db_1;
#export PATH=$ORACLE_HOME/bin:$PATH
#export ORACLE_SID=radius1
export ORACLE_HOME=/u01/app/odaorahome/oracle/product/19.0.0.0/dbhome_1
export PATH=$ORACLE_HOME/bin:$PATH
export ORACLE_SID=radius

export WA_PATH_SH=/u01/oracle/DB1RP/WP/
export WA_PATH_LOG=/u01/oracle/DB1RP/WP/logs/

echo "#DESC_ Add Job ID:531 RO: 3,4,8,9,10 at 05:30 AM. Web Alert 1-3"

sqlplus -s tt_radius/tt_radius@radius <<EOF >"$WA_LOG_FILE"
set timing on
set serveroutput on size 1000000

DECLARE
    PAID_TOTAL_COUNT     NUMBER := 0;
    UNPAID_TOTAL_COUNT   NUMBER := 0;
    SETWP_TOTAL_COUNT    NUMBER := 0;
    VAS_TOTAL_COUNT      NUMBER := 0;
BEGIN
    -- 1. Count paid users to be deleted
    SELECT COUNT(*) INTO PAID_TOTAL_COUNT
    FROM TT_RADIUS.TBL_USER_JOB t
    WHERE t.GROUP_ID = '531'
      AND NOT EXISTS (
        SELECT 1 FROM tt_mims.TMP_TBL_WEBPUSH_SOFT tbx
        WHERE tbx.USERNAME = t.username
    );

    -- 2. Count VAS users to be deleted (group_id 250)
    SELECT COUNT(*) INTO VAS_TOTAL_COUNT
    FROM TT_RADIUS.TBL_USER_JOB t
    WHERE t.GROUP_ID = '250'
      AND EXISTS (
        SELECT 1 FROM tt_mims.TMP_TBL_WEBPUSH_SOFT tbx
        WHERE tbx.USERNAME = t.username
    );

    -- 3. Delete paid users
    DELETE FROM TT_RADIUS.TBL_USER_JOB
    WHERE GROUP_ID = '531'
      AND NOT EXISTS (
        SELECT 1 FROM tt_mims.TMP_TBL_WEBPUSH_SOFT tbx
        WHERE tbx.USERNAME = TBL_USER_JOB.username
    );
    COMMIT;

    -- 4. Delete VAS users
    DELETE FROM TT_RADIUS.TBL_USER_JOB
    WHERE GROUP_ID = '250'
      AND EXISTS (
        SELECT 1 FROM tt_mims.TMP_TBL_WEBPUSH_SOFT tbx
        WHERE tbx.USERNAME = TBL_USER_JOB.username
    );
    COMMIT;

    -- 5. Count unpaid users to update
    SELECT COUNT(*) INTO UNPAID_TOTAL_COUNT
    FROM TT_RADIUS.TBL_USER_JOB t
    WHERE t.GROUP_ID = '531'
      AND EXISTS (
        SELECT 1 FROM tt_mims.TMP_TBL_WEBPUSH_SOFT tbx
        WHERE tbx.ZONE_ID IN ('3','4','8','9','10')
          AND tbx.USERNAME = t.username
    );

    -- 6. Update unpaid users
    UPDATE TT_RADIUS.TBL_USER_JOB t
    SET t.NUMBER_JOB = 1,
        t.START_JOB = SYSDATE,
        t.END_JOB = SYSDATE + 1,
        t.STATUS = 1
    WHERE t.GROUP_ID = '531'
      AND EXISTS (
        SELECT 1 FROM tt_mims.TMP_TBL_WEBPUSH_SOFT tbx
        WHERE tbx.USERNAME = t.username
    );
    COMMIT;

    -- 7. Count new users to insert
    SELECT COUNT(DISTINCT tbx.username) INTO SETWP_TOTAL_COUNT
    FROM tt_mims.TMP_TBL_WEBPUSH_SOFT tbx
    WHERE tbx.ZONE_ID IN ('3','4','8','9','10')
      AND NOT EXISTS (
        SELECT 1 FROM TT_RADIUS.TBL_USER_JOB t
        WHERE t.GROUP_ID = '531'
          AND t.username = tbx.username
    );

    -- 8. Delete old group 531 (if needed)
    DELETE FROM TT_RADIUS.TBL_USER_JOB
    WHERE GROUP_ID = '531';
    COMMIT;

    -- 9. Insert new users
    INSERT INTO TT_RADIUS.TBL_USER_JOB (
        username, group_id, priority_seq, number_job, start_job, end_job, status, zone_id
    )
    SELECT DISTINCT tbx.username, 531, 1, 1, SYSDATE, SYSDATE+1, 1, tbx.zone_id
    FROM tt_mims.TBL_WEBPUSH_SOFT tbx
    WHERE tbx.ZONE_ID IN ('1','2','3','4','5','6','7','8','9','10')
      AND tbx.PAY_DUE IN ('-7','-8')
      AND NOT EXISTS (
        SELECT 1 FROM TT_RADIUS.TBL_USER_JOB t
        WHERE t.GROUP_ID IN ('501','502','541','531')
          AND t.username = tbx.username
      )
      AND NOT EXISTS (
        SELECT 1 FROM TT_RADIUS.TBL_USER t3
        WHERE t3.GROUP_ID = '19'
          AND t3.username = tbx.username
      )
      AND tbx.username IN (
        SELECT username FROM TT_MIMS.tbl_cust3bbactive cust
        WHERE cust.offering_id NOT IN (
          SELECT offering_id FROM TT_MIMS.tbl_giga_tv_package
        )
      );
    COMMIT;

    -- 10. Output result summary
    DBMS_OUTPUT.PUT_LINE('#DESC_ Delete user paid [' || PAID_TOTAL_COUNT || ' rows]');
    DBMS_OUTPUT.PUT_LINE('#DESC_ Delete user vas [' || VAS_TOTAL_COUNT || ' rows]');
    DBMS_OUTPUT.PUT_LINE('#DESC_ Update unpaid users [' || UNPAID_TOTAL_COUNT || ' rows]');
    DBMS_OUTPUT.PUT_LINE('#DESC_ Insert new users [' || SETWP_TOTAL_COUNT || ' rows]');

EXCEPTION
    WHEN OTHERS THEN
      dbms_output.put_line('#DESC_ Problem in the add Web Push statement.'||SUBSTR(TO_CHAR(SQLCODE) || ': ' || SQLERRM, 1, 2000)  );
    ROLLBACK;
END;
/
EXIT;
EOF

# === END SECTION ===
echo "---------------------------------------"
echo "#DESC_ END at $(date '+%D %H:%M:%S')"
echo "---------------------------------------"

# === LOG & EMAIL SECTION ===
grep -E 'DESC_|Elapsed' "$WA_LOG_FILE" >"$WA_LOG_SUMMARY"
mailx -s "RADIUS_SCRIPT: Web Alert 1-3 Job ID:531 Summary - $(date '+%D')" $WA_MAIL <"$WA_LOG_SUMMARY"

# === CLEANUP ENV ===
unset WA_MAIL
unset WA_PATH_LOG
unset WA_PATH_SH
