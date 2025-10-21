#!/bin/sh
echo "---------------------------------------"
echo "#DESC_ Start at `date +%D' '%H:%M:%S ` "
echo "---------------------------------------"

export ORACLE_HOME=/u01/app/odaorahome/oracle/product/19.0.0.0/dbhome_1
export PATH=$ORACLE_HOME/bin:$PATH
export ORACLE_SID=radius

export WebP_PATH_SH=/u01/oracle/DB1RP/WP/
export WebP_PATH_LOG=/u01/oracle/DB1RP/WP/logs/
#export WebP_MAIL="krommavut.n@jasmine.com "
#export WebP_MAIL="radmin@3bbmail.com 3bb-alert@3bbmail.com "
export WebP_MAIL="radmin@3bbmail.com 3bb-alert@3bbmail.com pitipong.j@jasmine.com"

echo "#DESC_ Add Job ID:${1} RO: 1,2,3,4 at 09:00 AM. Web Push"
sqlplus tt_radius/tt_radius@radius << !
set timing on
set serveroutput on size 1000000

DECLARE

PAID_TOTAL_COUNT NUMBER;
UNPAID_TOTAL_COUNT NUMBER;
SETWP_TOTAL_COUNT NUMBER;
VAS_TOTAL_COUNT NUMBER;
half_one_payment NUMBER;

BEGIN

--step 1. instert user paid to tbl_user_job_paid

-- LOG_ PAID_TOTAL_COUNT
SELECT count(*) into PAID_TOTAL_COUNT
     FROM   TT_RADIUS.TBL_USER_JOB t
            WHERE
t.GROUP_ID in ('${1}')
AND
NOT EXISTS (SELECT 1 FROM tt_mims.TMP_TBL_WEBPUSH_SOFT tbx
                                     WHERE TBX.USERNAME = t.username);

-- LOG_ VAS_TOTAL_COUNT
SELECT count(*) into VAS_TOTAL_COUNT
     FROM   TT_RADIUS.TBL_USER_JOB t
            WHERE   t.GROUP_ID = '250'
                    AND EXISTS (SELECT 1 FROM tt_mims.TMP_TBL_WEBPUSH_SOFT tbx
                                     WHERE TBX.USERNAME = t.username);



-- INSERT INTO TT_RADIUS.TBL_USER_JOB_PAID (ZONE_ID,USERNAME,GROUP_ID,START_JOB,END_JOB)
--   SELECT   ZONE_ID,USERNAME,GROUP_ID,START_JOB,END_JOB
--     FROM   TT_RADIUS.TBL_USER_JOB t
--    WHERE
-- t.GROUP_ID in ('${1}')
-- AND NOT EXISTS (SELECT 1 FROM tt_mims.TMP_TBL_WEBPUSH_SOFT tbx
--                                     WHERE TBX.USERNAME = t.username);
--
-- commit;

-- step 2. delete user paid
delete TT_RADIUS.TBL_USER_JOB t
where
t.group_id in ('${1}')
and not exists (select 1 from tt_mims.TMP_TBL_WEBPUSH_SOFT  tbx
                     where TBX.USERNAME = t.username );
commit;
     -- step 2.1 delete user vas   update 25042012 krom
delete TT_RADIUS.TBL_USER_JOB t
where t.group_id ='250' and
exists (select 1 from tt_mims.TMP_TBL_WEBPUSH_SOFT  tbx
                     where TBX.USERNAME = t.username );
commit;

-- step 3.Update  User Unpaid

-- LOG_ UNPAID_TOTAL_COUNT RO '1','2'
select count(*) into UNPAID_TOTAL_COUNT from tt_radius.tbl_user_job t
      where
t.group_id in ('${1}')
and  exists (select 1 from tt_mims.TMP_TBL_WEBPUSH_SOFT  tbx
      where TBX.ZONE_ID in ('1','2') and TBX.USERNAME = t.username );

update tbl_user_job t
set t.NUMBER_JOB =1,
    t.start_job=sysdate,
    t.status=1,
    t.end_job=sysdate+1
where
t.group_id in ('${1}')
and exists (
              select 1 from tt_mims.TMP_TBL_WEBPUSH_SOFT  tbx where TBX.USERNAME = t.username
           );
-- and not exists (select 1 from tt_mims.TMP_WEBALERT_WHITELIST  t2 where t2.username =t.username ) ;
commit;


-- step 4. insert user from external table  not in job table
-- LOG_ SETWP_TOTAL_COUNT    UPPAID_TOTAL_COUNT RO '1','2'
select count(distinct tbx.username) into SETWP_TOTAL_COUNT
    from tt_mims.TMP_TBL_WEBPUSH_SOFT  tbx
       where TBX.ZONE_ID in ('1','2')
             and not exists (select 1 from tbl_user_job  t
             where t.group_id in ('${1}') and t.username =TBX.USERNAME );
-- and not exists (select 1 from tt_mims.TMP_WEBALERT_WHITELIST t where t.username =TBX.USERNAME );

-- step 5. delete user 505 old
delete tt_radius.tbl_user_job where group_id in ('501', '502', '505');
commit;

select ROUND(COUNT(distinct USERNAME)*(0.4),0) into half_one_payment from tt_mims.TMP_TBL_WEBPUSH_SOFT  where first_month_debt = '1';
commit;

Insert into TT_RADIUS.TBL_USER_JOB (username,group_id,priority_seq,number_job,start_job,end_job,status,zone_id)
select distinct tbx.username,${1},1,1,sysdate,sysdate+1,1,tbx.zone_id
from tt_mims.TBL_WEBPUSH_SOFT  tbx
where TBX.ZONE_ID in('1','2','3','4','5','6','7','8','9','10')
--where TBX.first_month_debt = '1'
and tbx.pay_due in ('3', '7', '11', '14', '17', '20', '23', '25', '27', '29', '31')
and not exists (select 1 from TT_RADIUS.tbl_user_job t where t.group_id in ('${1}') and t.username = TBX.USERNAME )
and not exists (select 1 from TT_RADIUS.TBL_USER t3 where t3.group_id = '19' and t3.username = TBX.username)
and tbx.username in (select username from TT_MIMS.tbl_cust3bbactive cust where cust.offering_id not in (select giga.offering_id from TT_MIMS.tbl_giga_tv_package giga));
--and not exists (select 1 from tt_mims.sch_tmp_igmore_wa1 cus where  cus.username = tbx.username);
--AND NOT EXISTS (SELECT 1 FROM TT_MIMS.TMP_GEN_WA_CLICK T4 WHERE T4.USERNAME = TBX.USERNAME)
--and rownum < half_one_payment ;
-- and not exists (select 1 from tt_mims.TMP_WEBALERT_WHITELIST  t where t.username =TBX.USERNAME );
-- and not exists (select 1 from tt_radius.tbl_user  t where t.group_id ='301' and t.username =TBX.USERNAME );
commit;

-- Insert into TT_RADIUS.TBL_USER_JOB (username,group_id,priority_seq,number_job,start_job,end_job,status,zone_id)
-- select distinct CONCAT( substr(tbx.username,0,instr(tbx.username,'@')-1), '@3bbsmart' ) as username,${1},1,1,sysdate,sysdate+1,1,tbx.zone_id
-- from tt_mims.TBL_WEBPUSH_SOFT  tbx
-- where TBX.ZONE_ID in('1','2','3','4','5')
-- and tbx.pay_due in ('3', '7', '11', '14', '17', '20', '23', '25', '27', '29', '31')
-- --and not exists (select 1 from TT_RADIUS.tbl_user_job t where t.group_id in ('${1}') and t.username = TBX.USERNAME )
-- and not exists (select 1 from TT_RADIUS.TBL_USER t3 where t3.group_id = '19' and t3.username = TBX.username)
-- and substr(tbx.username,instr(tbx.username,'@')+1,length(tbx.username)) in ('3bbnet')
-- and tbx.username not in (select username from TT_MIMS.tbl_cust3bbactive cust, TT_MIMS.tbl_giga_tv_package giga where cust.offering_id = giga.offering_id);
-- commit;

-- ----------------------------------------------

-- update TT_RADIUS.TBL_USER_JOB set group_id='500' where zone_id in ('1','2','3','4','7','10') and group_id in ('200');
-- commit;

DBMS_OUTPUT.PUT_LINE('#DESC_ Delete user paid['||PAID_TOTAL_COUNT||' rows]');
DBMS_OUTPUT.PUT_LINE('#DESC_ Delete user vas['||VAS_TOTAL_COUNT||' rows]');
DBMS_OUTPUT.PUT_LINE('#DESC_ Update reset user unpaid['||UNPAID_TOTAL_COUNT||' rows]');
DBMS_OUTPUT.PUT_LINE('#DESC_ Set new user to webpush['||SETWP_TOTAL_COUNT||' rows]');



EXCEPTION
    WHEN OTHERS THEN
      dbms_output.put_line('#DESC_ Problem in the add Web Push statement.'||SUBSTR(TO_CHAR(SQLCODE) || ': ' || SQLERRM, 1, 2000)  );
    ROLLBACK;
END;
/
EXIT;
!
echo "---------------------------------------"
echo "#DESC_ END at `date +%D' '%H:%M:%S ` "
echo "---------------------------------------"

cat ${WebP_PATH_LOG}webpush_09_00.log |grep -E 'DESC_|Elapsed' > ${WebP_PATH_LOG}m_webpush_09_00.log
mailx -s "RADIUS_SCRIPTS : Web_Push:Add Job ID:${1} RO: 3,4,5 at 09:00 AM. Web Push `date +%D`"  ${WebP_MAIL} < ${WebP_PATH_LOG}m_webpush_09_00.log

unset WebP_MAIL
unset WebP_PATH_LOG
unset WebP_PATH_SH
