%%----------------------------------------------------
%% 日期函数，作为calendar模块的补充，calendar模块已有的功能不再提供
%%
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------
-module(date).
-export(
    [
        now/0
        ,unixtime/0
        ,unixtime/1
        ,time_sec/1
        ,next_hour/0
        ,is_valid/2
        ,is_same_day/2
        ,now_diff/2
        ,next_diff/3
        ,next_diff/2
        ,next_diff/1
        ,week_next_diff/2
        ,week_next_diff/3
        ,diff/2
        ,diff/3
        ,day_diff/2
        ,time_left/2
        ,datetime_to_seconds/1
        ,seconds_to_datetime/1
        ,is_today/1
        ,is_today_five/1
        ,is_same_week/2
        ,is_same_week/3
        ,is_same_month/2
        ,is_same_month/3
        ,day_of_the_week/0
        ,day_of_the_week/1
        ,day_of_the_week/3
        ,open_srv_day/0
        ,parse_time/1
        ,parse_time/2
        ,local_stamp/0
        ,parse_str_date/1
        ,parse_str_time/1

        ,next_time_correction/1
        ,next_time_correction/2
        ,unixtime_utc/0
        ,datetime_to_seconds_utc/1
        ,seconds_to_datetime_utc/1
    ]
).

-include("common.hrl").
-include("var.hrl").
-define(DAYS_PER_YEAR, 365).
-define(DAYS_PER_LEAP_YEAR, 366).
-define(gregorian_1970, 62167219200).

%% @doc 获取erlang:now()/os:timestamp().
-spec now() -> {non_neg_integer(), non_neg_integer(), non_neg_integer()}.
now() ->
    os:timestamp().

%% @doc 取得当前的unix时间戳
-spec unixtime() -> pos_integer().
unixtime() ->
    {M, S, _} = ?MODULE:now(),
    M * 1000000 + S.

%% @doc 返回相应类型的unix时间戳
%% <ul>
%% <li>ms: 取得当前的unix时间戳，精确到毫秒</li>
%% <li>zero: 获取当天0时0分0秒的时间戳</li>
%% <li>{zero, Ts}: 根据给出的时间戳，获取与该时间戳同一天的零时。当时间为0时，返回值有可能是负值，因为这里有时区偏移值(例如北京时间就可能是-28800)</li>
%% <li>{next_day, Ts}: 根据给出的时间戳，获取该时间戳第二天的零时</li>
%% <li>{next_time, Ts}::根据给出的天时间（距离0点的时间, 如3600），取出下一个该时间戳</li>
%% </ul>
-spec unixtime(X) -> pos_integer() when
    X :: ms | zero | {zero, pos_integer()} | {next_day, pos_integer()}.
unixtime(ms) ->
    {S1, S2, S3} = ?MODULE:now(),
    trunc(S1 * 1000000000 + S2 * 1000 + S3 / 1000);
unixtime(zero) ->
    var:date_var(?var_date_zero);
    %% {M, S, MS} = ?MODULE:now(),
    %% {_, Time} = calendar:now_to_local_time({M, S, MS}),
    %% M * 1000000 + S - calendar:time_to_seconds(Time);
    %% unixtime() - calendar:time_to_seconds(time());
unixtime({zero, Ts}) ->
    Base = unixtime(zero),
    case Ts > Base of
        false -> Base - util:ceil((Base - Ts) / 86400) * 86400;
        true -> (Ts - Base) div 86400 * 86400 + Base
    end;
unixtime({five, Ts}) ->
    unixtime({zero, Ts}) + ?hour_s(5);
unixtime({next_day, Ts}) ->
    unixtime({zero, Ts}) + 86400;
unixtime({next_time, DayTs}) ->
    Now = unixtime(),
    NextT = next_diff(DayTs),
    Now + NextT;
unixtime({month, {D,H,M,S}}) ->
    var:date_var(?var_date_month_start) + ?day_s(D-1) + ?hour_s(H) + ?minu_s(M) + S;
unixtime({next_month, {D,H,M,S}}) ->
    var:date_var(?var_date_next_month_start) + ?day_s(D-1) + ?hour_s(H) + ?minu_s(M) + S;
unixtime({month_time, {D,H,M,S}}) ->
    Now = unixtime(),
    Month = unixtime({month, {D,H,M,S}}),
    case Month > Now of
        true -> Month;
        _ -> unixtime({next_month, {D,H,M,S}})
    end.

%% @doc time转成秒
-spec time_sec(tuple()) -> pos_integer().
time_sec({Day, Hour, Minu, Sec}) ->
    ?day_s(Day) + ?hour_s(Hour) + ?minu_s(Minu) + Sec;
time_sec({Hour, Minu, Sec}) ->
    ?hour_s(Hour) + ?minu_s(Minu) + Sec.

%% @doc 距离下一整点小时时间
-spec next_hour() -> pos_integer().
next_hour() ->
    {_, Min, Sec} = time(),
    3600 - Min * 60 - Sec.

%% @doc 计算开服第几天
-spec open_srv_day() -> non_neg_integer().
open_srv_day() ->
    day_diff(sys_env:get(open_timestamp_zero), unixtime()) + 1.

%% @doc 指定的时间戳与当前时间相比
%% @see diff/3
-spec diff(atom(), pos_integer()) -> pos_integer().
diff(T, Ts) ->
    diff(T, Ts, unixtime(ms)).

%% @doc 比较两个时间戳
%% <div>注意: 该函数只返回整数，比如3.5天会变成3天，也就是说比较的意思是相距3天或以上</div>
%% <ul>
%% <li>second: 比较两个时间相差的秒数<div>
%% <li>minute: 比较两个时间相差的分钟数<div>
%% <li>hour: 比较两个时间相差的小时数<div>
%% <li>day: 比较两个时间相差的天数</div>
%% </ul>
-spec diff(atom(), pos_integer(), pos_integer()) -> pos_integer().
diff(second, Ts1, Ts2) ->
    Ts1 - Ts2;
diff(minute, Ts1, Ts2) ->
    trunc((Ts1 - Ts2) / 60);
diff(hour, Ts1, Ts2) ->
    trunc((Ts1 - Ts2) / 3600);
diff(day, Ts1, Ts2) ->
    trunc((Ts1 - Ts2) / 86400).

%% @doc 两个unixtime相差的天数,相邻2天返回1
%% return int() 相差的天数
day_diff(FromTime, ToTime) when ToTime > FromTime ->
    FromDate = unixtime({zero, FromTime}),
    ToDate = unixtime({zero, ToTime}),
    case (ToDate - FromDate) / (3600 * 24) of
        Diff when Diff < 0 -> 0;
        Diff -> round(Diff)
    end;
day_diff(FromTime, ToTime) when ToTime =:= FromTime -> 0;
day_diff(FromTime, ToTime) -> day_diff(ToTime, FromTime).

%% @doc 取得当前距离指定时间下次到达时相差的秒数
-spec next_diff(H, M, S) -> Seconds when
    H :: 0..23,
    M :: 0..59,
    S :: 0..59,
    Seconds :: pos_integer().
next_diff(H, M, S) ->
    Sec = H * 3600 + M * 60 + S,
    next_diff(Sec).
-spec next_diff(0..86400 | [0..86400]) -> Seconds::pos_integer().
next_diff(L = [_ | _]) ->
    lists:min([next_diff(Sec) || Sec <- L]);
next_diff({H, M, S}) ->
    next_diff(H, M, S);
next_diff(Sec) ->
    %% Now = datetime(),
    %% next_diff(Sec, Now).
    DaySec = calendar:time_to_seconds(time()),
    case Sec > DaySec of
        true -> Sec - DaySec;
        false -> Sec + 86400 - DaySec
    end.
next_diff(Sec, T) ->
    Zero = unixtime({zero, T}),
    Base = Zero + Sec, %% 取当天距离X的时间为指定时间
    case Base > T of
        true -> Base - T; %% 当前时间比指定时间小 直接返回差距
        false -> Base + 86400 - T %% 当前时间比指定时间大 加上一天时间后求差
    end.

%% @doc 取得当前距离指定时间下次到达时相差的秒数 指定周天
-spec week_next_diff([1..7], 0..86400 | [0..86400]) -> Seconds::pos_integer().
week_next_diff([1,2,3,4,5,6,7], SecL) ->
    next_diff(SecL);
week_next_diff(WeekDays, SecL = [_ | _]) ->
    Now = unixtime(),
    lists:min([week_next_diff(WeekDays, Now, Sec) || Sec <- SecL]);
week_next_diff(WeekDays = [_ | _], 86400) ->
    week_next_diff(WeekDays, 86399) + 1;
week_next_diff(WeekDays = [_ | _], Sec) ->
    Now = unixtime(),
    week_next_diff(WeekDays, Now, Sec).
    %% DaySec = calendar:time_to_seconds(time()),
    %% case Sec > DaySec of
    %%     true -> do_week_next_diff(var:date_var(?var_date_week_day), WeekDays, Sec - DaySec, 0);
    %%     false -> do_week_next_diff(var:date_var(?var_date_week_day) + 1, WeekDays, Sec + 86400 - DaySec, 0)
    %% end.
week_next_diff([1,2,3,4,5,6,7], _T, SecL) ->
    next_diff(SecL);
week_next_diff(WeekDays = [_ | _], T, Sec) ->
    NextT = next_diff(Sec),
    WeekDay = day_of_the_week(T + NextT),
    do_week_next_diff(WeekDay, WeekDays, NextT, 0).
do_week_next_diff(_WeekDay, _WeekDays, _NextT, N) when N > 7 ->
    io:format("[~w:~w]error:WeekDays:~w", [?MODULE, ?LINE, _WeekDays]),
    0;
do_week_next_diff(WeekDay, WeekDays, NextT, N) ->
    case lists:member(WeekDay, WeekDays) of
        true -> NextT;
        false when WeekDay >= 7 -> do_week_next_diff(1, WeekDays, NextT + 86400, N + 1);
        false -> do_week_next_diff(WeekDay + 1, WeekDays, NextT + 86400, N + 1)
    end.

%% @doc 当前距离N天后某时刻的相差秒数
-spec now_diff(N, {H, I, S}) -> integer() when
    N :: today | tomorrow | non_neg_integer(),
    H :: 0..23,
    I :: 0..59,
    S :: 0..59.
now_diff(today, {H, I, S})  ->
    now_diff(0, {H, I, S});
now_diff(tomorrow, {H, I, S}) ->
    now_diff(1, {H, I, S});
now_diff(N, {H, I, S}) when is_integer(N), N >= 0 ->
    {_, Time} = calendar:local_time(),
    N * 86400 + calendar:time_to_seconds({H, I, S}) - calendar:time_to_seconds(Time).

%% @doc 检测是否为有效的日期或时间
-spec is_valid(T, Datetime) -> boolean() when
    T :: date | time | datetime,
    Datetime :: {Y, M, D} | {H, I, S} | {{Y, M, D}, {H, I, S}},
    Y :: pos_integer(),
    M :: pos_integer(),
    D :: pos_integer(),
    H :: non_neg_integer(),
    I :: non_neg_integer(),
    S :: non_neg_integer().
is_valid(date, Date) ->
    calendar:valid_date(Date);
is_valid(time, {H, I, S}) ->
    H >= 0 andalso H < 24 andalso I >= 0 andalso I < 60 andalso S >= 0 andalso S < 60;
is_valid(datetime, {Date, Time}) ->
    calendar:valid_date(Date) andalso is_valid(time, Time);
is_valid(_, _) ->
    false.

%% @spec time_left(TimeMax::integer(), Begin::erlang:timestamp()) -> integer()
%% @doc 计算剩余时间，单位：毫秒
time_left(TimeMax, Begin) ->
    TL = util:floor(TimeMax - timer:now_diff(erlang:timestamp(), Begin) / 1000),
    case TL > 0 of
        true -> TL;
        false -> 0
    end.

%% @doc 比较两个unixtime是否同一天
-spec is_same_day(Ts1, Ts2) -> boolean() when
    Ts1 :: pos_integer(),
    Ts2 :: pos_integer().
is_same_day(Ts1, Ts2) when Ts2 > Ts1 -> is_same_day(Ts2, Ts1);
is_same_day(Ts1, Ts2) when Ts1 - Ts2 > 86400 -> false;
is_same_day(Ts1, Ts2) ->
    unixtime({zero, Ts1}) =:= unixtime({zero, Ts2}).

%% @doc 判断一个时间戳是否为今天
-spec is_today(pos_integer()) -> boolean().
is_today(0) -> false;
is_today(Unixtime) ->
    unixtime(zero) =:= unixtime({zero, Unixtime}).

%% @doc 判断一个时间戳是否同一天5点
-spec is_today_five(pos_integer()) -> boolean().
is_today_five(0) -> false;
is_today_five(Unixtime) ->
    unixtime({zero, unixtime() - ?hour_s(5)}) =:= unixtime({zero, Unixtime - ?hour_s(5)}).

%% @doc 判断两个unixtime是否为同一周
is_same_week(Ts1, Ts2) ->
    is_same_week(Ts1, Ts2, 0).
is_same_week(Ts1, Ts2, OffSet) when Ts1 > Ts2 ->
    is_same_week(Ts2, Ts1, OffSet);
is_same_week(Ts1, Ts2, _OffSet) when Ts2 - Ts1 >= 604800 ->
    false;
is_same_week(Ts1, Ts2, OffSet) ->
    %% {Date1, _} = seconds_to_datetime(Ts1),
    %% {Date2, _} = seconds_to_datetime(Ts2),
    %% calendar:iso_week_number(Date1) =:= calendar:iso_week_number(Date2).
    BaseT = 1388937600 + OffSet,   %% 2014年1月6日0点0分0秒 星期一
    WeekS = 604800,
    W1 = (Ts1 - BaseT) div WeekS,
    W2 = (Ts2 - BaseT) div WeekS,
    W1 =:= W2.

%% @doc 判断两个unixtime是否为同一月份
is_same_month(Ts1, Ts2) ->
    is_same_month(Ts1, Ts2, 0).
is_same_month({{Y, M, _}, _}, {{Y, M, _}, _}, 0) -> true; %%  没有偏移值
is_same_month({_, _}, {_, _}, 0) -> false; %%  没有偏移值
is_same_month({{Y, M, D1}, {Hour1, Min1, Sec1}}, {{Y, M, D2}, {Hour2, Min2, Sec2}}, OffSet) -> %% 年月相同
    T1 = D1 * 86400 + 3600 * Hour1 + Min1 * 60 + Sec1,
    T2 = D2 * 86400 + 3600 * Hour2 + Min2 * 60 + Sec2,
    (T1 =< OffSet andalso T2 =< OffSet) orelse (T1 >= OffSet andalso T2 >= OffSet); %% 在偏移值的同一则
is_same_month(Dt1 = {{Y1, M1, _}, _}, Dt2 = {{Y2, M2, _}, _}, OffSet) when
Y1 > Y2 orelse (Y1 =:= Y2 andalso M1 > M2) -> %% 调换时间顺序使后面的时间值比前面的时间值大
    is_same_month(Dt2, Dt1, OffSet);
is_same_month({{Y1, M1, D1}, {Hour1, Min1, Sec1}}, {{Y2, M2, D2}, {Hour2, Min2, Sec2}}, OffSet) when  %% 相邻月份处理
(Y1 =:= Y2 andalso M1 + 1 =:= M2)
orelse (Y1 + 1 =:= Y2 andalso M1 =:= 12 andalso M2 =:= 1) ->
    T1 = D1 * 86400 + 3600 * Hour1 + Min1 * 60 + Sec1,
    T2 = D2 * 86400 + 3600 * Hour2 + Min2 * 60 + Sec2,
    T1 > OffSet andalso T2 =< OffSet; %% 前一个月在偏移右则 后一个月在偏移左则
is_same_month(Ts1, Ts2, OffSet) when is_integer(Ts1) andalso is_integer(Ts2) ->
    Dt1 = date:seconds_to_datetime(Ts1),
    Dt2 = date:seconds_to_datetime(Ts2),
    is_same_month(Dt1, Dt2, OffSet);
is_same_month(_Dt1, _Dt2, _OffSet) ->
    false.

%% @doc 将日期转换unix时间戳
-spec datetime_to_seconds(DateTime) -> false | Seconds when
    DateTime :: {{Y, M, D}, {H, M, S}},
    Y :: pos_integer(),
    M :: 1..12,
    D :: 1..31,
    H :: 0..23,
    M :: 0..59,
    S :: 0..59,
    Seconds :: pos_integer().
datetime_to_seconds({Year, Month, Day, Hour, Minute, Second}) ->
    datetime_to_seconds({{Year, Month, Day}, {Hour, Minute, Second}});
datetime_to_seconds(DateTime) ->
    case catch ets:lookup(date_parse, DateTime) of %% 增加缓存 时间计算很消耗CPU
        [{_, T}] when is_integer(T) -> T;
        _ ->
            %% LocalStamp = local_stamp(),
            %% T = calendar:datetime_to_gregorian_seconds(DateTime) - LocalStamp,
            T = calendar:datetime_to_gregorian_seconds(erlang:localtime_to_universaltime(DateTime)) - ?gregorian_1970,
            catch ets:insert(date_parse, {DateTime, T}),
            T
            %% case calendar:local_time_to_universal_time_dst(DateTime) of
            %%     [] -> false;
            %%     [_, Udate] ->
            %%         T = calendar:datetime_to_gregorian_seconds(Udate) - 719528 * 24 * 3600,
            %%         put({datetime_to_seconds, DateTime}, T),
            %%         T;
            %%     [Udate] ->
            %%         T = calendar:datetime_to_gregorian_seconds(Udate) - 719528 * 24 * 3600,
            %%         put({datetime_to_seconds, DateTime}, T),
            %%         T
            %% end
    end.

%% @doc 将Unixtime转换成当地时间
-spec seconds_to_datetime(Unixtime) -> {{Y :: non_neg_integer(), M :: non_neg_integer(), D:: non_neg_integer()}, {HH :: non_neg_integer(), MM :: non_neg_integer, SS :: non_neg_integer()}} when
    Unixtime :: non_neg_integer().
seconds_to_datetime(Unixtime) ->
    erlang:universaltime_to_localtime(calendar:gregorian_seconds_to_datetime(Unixtime+ ?gregorian_1970)). 
    %% LocalStamp = local_stamp(),
    %% TimeStamp = Unixtime + LocalStamp,
    %% calendar:gregorian_seconds_to_datetime(TimeStamp).

local_stamp() ->
    case get(local_stamp) of
        T when is_integer(T) -> T;
        _ ->
            Local = erlang:universaltime_to_localtime({{1970, 1, 1}, {0,0,0}}),
            T = calendar:datetime_to_gregorian_seconds(Local),
            put(local_stamp, T),
            T
    end.

%% 本地固定时间点偏移值修正处理
-ifdef(time_correction).
next_time_correction(Sec) -> 
    next_time_correction(calendar:local_time(), Sec).
next_time_correction(LocalUnixtime, Sec) when is_integer(LocalUnixtime) ->
    do_next_time_correction(datetime_to_seconds_utc(seconds_to_datetime(LocalUnixtime)), Sec) - LocalUnixtime.
next_time_correction(LocalDateTime, Sec) ->
    do_next_time_correction(datetime_to_seconds_utc(LocalDateTime), Sec) - datetime_to_seconds(LocalDateTime).
do_next_time_correction(UnixtimeUtc, Sec) ->
    DateTimeUtc = seconds_to_datetime_utc(UnixtimeUtc + Sec),
    LocalUnixtime = calendar:datetime_to_gregorian_seconds(erlang:localtime_to_universaltime(DateTimeUtc)) - ?gregorian_1970,
    LocalUnixtime.
-else.
next_time_correction(Sec) -> Sec.
next_time_correction(_, Sec) -> Sec.
-endif.

%% 当前世界时间
unixtime_utc() ->
    datetime_to_seconds_utc(calendar:universal_time()).

% 时间转时间戳，格式：{{2013,11,13}, {18,0,0}} 世界时间
datetime_to_seconds_utc(DateTime) ->
    calendar:datetime_to_gregorian_seconds(DateTime) - ?gregorian_1970.

% 时间戳转时间  世界时间
seconds_to_datetime_utc(Timestamp) ->
    calendar:gregorian_seconds_to_datetime(Timestamp + ?gregorian_1970).

%% @doc 获取今天是周几
-spec day_of_the_week() -> 1..7.
day_of_the_week() ->
    day_of_the_week(date()).

%% @doc 把Unixtime转换成星期几
-spec day_of_the_week(Unixtime :: non_neg_integer() | {Y::pos_integer(), M::pos_integer(), D::pos_integer()}) -> 1..7.
day_of_the_week({Y, M, D}) ->
    day_of_the_week(Y, M ,D);
day_of_the_week(Unixtime) ->
    {{Y, M, D}, _} = seconds_to_datetime(Unixtime),
    day_of_the_week(Y, M ,D).
%%     BaseT = 1420387200,  %% 2015/1/5 0:0:0 星期一 0点
%%     WeekSes = 604800,
%%     case Unixtime >= BaseT of
%%         true -> ((Unixtime - BaseT) rem WeekSes) div 86400 + 1;
%%         false -> 7 - ((BaseT - Unixtime) rem WeekSes) div 86400
%%     end.

%% @doc 把日期转换成星期几
-spec day_of_the_week(Year :: non_neg_integer(), Month :: non_neg_integer(), Day :: non_neg_integer()) -> 1..7.
day_of_the_week(Year, Month, Day) ->
    (date_to_gregorian_days(Year, Month, Day) + 5) rem 7 + 1.

%% ========================================
%% 内部方法
%% ========================================
%% 计算离0000年1月1日到现在有多少天
date_to_gregorian_days(Year, Month, Day) when is_integer(Day), Day > 0 ->
    Last = last_day_of_the_month(Year, Month),
    if
        Day =< Last ->
            dy(Year) + dm(Month) + df(Year, Month) + Day -1
    end.

%% 计算指定年月有多少天 -> 28..31
last_day_of_the_month(Year, Month) when is_integer(Year), Year >= 0 ->
    do_last_day_of_the_month(Year, Month).
do_last_day_of_the_month(_, 4) -> 30;
do_last_day_of_the_month(_, 6) -> 30;
do_last_day_of_the_month(_, 9) -> 30;
do_last_day_of_the_month(_, 11) -> 30;
do_last_day_of_the_month(Y, 2) ->
    case is_leap_year(Y) of
        true -> 29;
        false -> 28
    end;
do_last_day_of_the_month(_, M) when is_integer(M), M>0, M<13 -> 31.

%% 是否闰年 -> true | false
is_leap_year(Year) when Year rem 4 =:= 0, Year rem 100 > 0 ->
    true;
is_leap_year(Year) when Year rem 400 =:= 0 ->
    true;
is_leap_year(_) -> false.

%% Days in previous years
dy(Year) when Year =< 0 -> 0;
dy(Year) ->
    X = Year - 1,
    (X div 4) - (X div 100) + (X div 400) + X * ?DAYS_PER_YEAR + ?DAYS_PER_LEAP_YEAR.

%% Returns the total number of days in all months preceeding month, for an oridinary year
dm(1) -> 0;
dm(2) -> 31;
dm(3) -> 59;
dm(4) -> 90;
dm(5) -> 120;
dm(6) -> 151;
dm(7) -> 181;
dm(8) -> 212;
dm(9) -> 243;
dm(10) -> 273;
dm(11) -> 304;
dm(12) -> 334.

%% Accounts for an extra day in February if Year is a leap year, and if Month > 2
df(_, Month) when Month < 3 -> 0;
df(Year, _) ->
    case is_leap_year(Year) of
        true -> 1;
        false -> 0
    end.
%% @doc 时间解析
-spec parse_time(term()) -> non_neg_integer().
parse_time({day, OffSet}) -> var:date_var(?var_date_zero) + OffSet;
parse_time({open_day, T}) -> sys_env:get(open_timestamp_zero) + (T - 1) * 86400;
parse_time({open_day, T, OffSet}) -> sys_env:get(open_timestamp_zero) + (T - 1) * 86400 + OffSet;
parse_time({merge_day, T}) -> sys_env:get(merge_timestamp_zero) + (T - 1) * 86400;
parse_time({merge_day, T, OffSet}) -> sys_env:get(merge_timestamp_zero) + (T - 1) * 86400 + OffSet;
parse_time(T) when is_integer(T) -> T;
parse_time({Year, Month, Day, Hour, Minute, Second}) -> datetime_to_seconds({{Year, Month, Day}, {Hour, Minute, Second}});
parse_time({{Year, Month, Day}, {Hour, Minute, Second}}) -> datetime_to_seconds({{Year, Month, Day}, {Hour, Minute, Second}});
parse_time(T) ->
    ?ERR("错误的时间格式：~w", [T]),
    -0.

%% @doc 双时间解析
-spec parse_time(any(), any()) -> {non_neg_integer(), non_neg_integer()}.
parse_time({week, Sday, SOffSet}, {week, Eday, EOffSet}) ->
    Week = var:date_var(?var_date_week_day),
    ZeroT = date:unixtime(zero),
    %% ?INFO("Sday:~w Eday:~w Week:~w", [Sday, Eday, Week]),
    if
        %% 非跨周情况
        Sday =< Eday andalso Week >= Sday andalso Week =< Eday -> %% 如当前是周六 要求是周五到周日
            {ZeroT - (Week - Sday) * 86400 + SOffSet, ZeroT + (Eday - Week) * 86400 + EOffSet};
        Sday =< Eday andalso Week < Sday -> %% 如当前是周二 要求是周六到周日
            {ZeroT + (Sday - Week) * 86400 + SOffSet, ZeroT + (Eday - Week) * 86400 + EOffSet};
        Sday =< Eday -> %% 如当前是周六 要求是周二到周三 取下一周
            {ZeroT + (Sday + 7 - Week) * 86400 + SOffSet, ZeroT + (Eday + 7 - Week) * 86400 + EOffSet};
        %% 跨周情况 Sday > Eday
        Week =< Sday andalso Week > Eday -> %% 如当前是周五 要求是周六到周二
            {ZeroT + (Sday - Week) * 86400 + SOffSet, ZeroT + (Eday + 7 - Week) * 86400 + EOffSet};
        Week >= Sday andalso Week > Eday -> %% 如当前是周五 要求是周四到周二
            {ZeroT - (Week - Sday) * 86400 + SOffSet, ZeroT + (Eday + 7 - Week) * 86400 + EOffSet};
        true -> %% 如当前是周一 要求是周六到周二 跨周情况
            {ZeroT - (Week + 7 - Sday) * 86400 + SOffSet, ZeroT + (Eday - Week) * 86400 + EOffSet}
    end;
parse_time(StartT, EndT) ->
    {parse_time(StartT), parse_time(EndT)}.

%% @spec parse_date(Date) ->{Year,Mon,Day} |false
%% Date="2012-2-2"
%% Y=int()
%% M=int()
%% D=int()
%% @doc 解析日期
parse_str_date(Date) when is_list(Date) ->
    %%去掉两边空格
    Date1 = string_util:trim(Date, "$\s"),
    [Y, M, D] = string:tokens(Date, "-"),
    Date2 = {list_to_integer(Y), list_to_integer(M), list_to_integer(D)},
    case calendar:valid_date(Date1) of
        true ->
            Date2;
        _ ->
            false
    end.

%% @spec parse_time(Time) ->{H,M,S} |false
%% Time="09:00:00"
%% H=int()
%% M=int()
%% S=int()
%% @doc 解析时间
parse_str_time(Time) when is_list(Time) ->
    Time1 = string_util:trim(Time, "$\s"),
    [H, M, S] = string:tokens(Time1, ":"),
    case check_list([{H, 24}, {M, 60}, {S, 60}]) of
        {_, false} ->
            false;
        {[H1, M1, S1], true} ->
            {H1, M1, S1}
    end.
%%验证时间
check_list(List) ->
    lists:mapfoldl(
        fun({L, N}, B) ->
            V = list_to_integer(L),
            if
                (V >= 0) and (V =< N) ->
                    {V, B};
                true ->
                    {false, false}
            end
        end, true, List).
