%%----------------------------------------------------
% 变量版本转换处理
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(var_ver).
-export([do/1]).
-include("common.hrl").
-include("var.hrl").

do({m_var, Ver = 1, LastResetTime, LastResetDay, LastResetFive, LastResetWeek, LastAccTime, AccTime, DayLogin, TotalAccTime, AccDays, BestDays, NowDays, MonthDays, DayVars, FiveVars, WeekVars, MonthVars, TimeoutVars, AccVars, OtherVars}) ->
    WeekFiveVars = [],
    WeekFiveTime = date:unixtime(),
    do({m_var, Ver + 1, LastResetTime, LastResetDay, LastResetFive, LastResetWeek, LastAccTime, AccTime, DayLogin, TotalAccTime, AccDays, BestDays, NowDays, MonthDays, DayVars, FiveVars, WeekVars, MonthVars, TimeoutVars, AccVars, OtherVars, WeekFiveVars, WeekFiveTime});
do({m_var, Ver = 2, LastResetTime, LastResetDay, LastResetFive, LastResetWeek, LastAccTime, AccTime, DayLogin, TotalAccTime, AccDays, BestDays, NowDays, MonthDays, DayVars, FiveVars, WeekVars, MonthVars, TimeoutVars, AccVars, OtherVars, WeekFiveVars, WeekFiveTime}) ->
    AccLoginCount = DayLogin,
    LoginChargeCount = 0,
    LoginChargeNum = 0,
    AccChargeCount = 0,
    do({m_var, Ver + 1, LastResetTime, LastResetDay, LastResetFive, LastResetWeek, LastAccTime, AccTime, LoginChargeCount, AccChargeCount, LoginChargeNum, DayLogin, AccLoginCount, TotalAccTime, AccDays, BestDays, NowDays, MonthDays, DayVars, FiveVars, WeekVars, MonthVars, TimeoutVars, AccVars, OtherVars, WeekFiveVars, WeekFiveTime});
do(MVar = #m_var{ver = ?VAR_VER}) ->
    {ok, MVar};
do(_) ->
    {false, ?T("版本转换失败")}.
