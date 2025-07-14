%%----------------------------------------------------
%% 战力飞升礼包(0.1元)活动
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------

-module(holiday_dime).
-export([
    init/0
    ,zero_flush/1
    ,apply_timer/1
    ,login/1
    ,level_up/2
    ,push_base_info/1
    ,check_open/1
    ,get_award/2
    ,fire/2
]).
-include("common.hrl").
-include("role.hrl").
-include("holiday.hrl").
-include("holiday_dime.hrl").
-include("var.hrl").
-include("timer.hrl").
-include("activity.hrl").

%% @doc 初始化
-spec init() -> #m_holiday_dime{}.
init() -> #m_holiday_dime{}.

%% @doc 0点更新
-spec zero_flush(#role{}) -> {ok, #role{}}.
zero_flush(Role = #role{m_holiday_dime = #m_holiday_dime{period = OldPeriod, end_time = OldEndTime}}) ->
    NewRole =
        case check_open(Role) of
            {ok, _} ->
                TRole = set_timer(Role, OldEndTime),
                set_activity_status(OldPeriod, ?activity_status_start, []),
                TRole;
            _ ->
                {Period, _StartTime, EndTime} = calc_period(Role),
                if
                    Period =:= 0 -> %% 活动未开启
                        NRole1 = #role{m_holiday_dime = MH1} = Role,
                        NewMH = MH1#m_holiday_dime{period = 0, end_time = 0, is_buy = ?false, award_list = [], ext = []},
                        NRole2 = NRole1#role{m_holiday_dime = NewMH},
                        set_activity_status(OldPeriod, ?activity_status_end, []),
                        NRole2;
                    OldPeriod =/= Period -> %% 换期
                        NRole1 = #role{m_holiday_dime = MH1} = Role,
                        NewMH = MH1#m_holiday_dime{period = Period, end_time = EndTime, is_buy = ?false, award_list = [], ext = []},
                        NRole2 = NRole1#role{m_holiday_dime = NewMH},
                        set_activity_status(OldPeriod, ?activity_status_end, []),
                        set_activity_status(Period, ?activity_status_start, []),
                        TRole = set_timer(NRole2, EndTime),
                        TRole;
                    true -> %% 当前正在开启中
                        TRole = set_timer(Role, OldEndTime),
                        set_activity_status(OldPeriod, ?activity_status_start, []),
                        TRole
                end
        end,
    push_base_info(NewRole),
    {ok, NewRole}.

%% 设置定时器，关闭图标
set_timer(Role = #role{m_holiday_dime = #m_holiday_dime{}}, EndTime) ->
    Time = max(1, EndTime - date:unixtime() + 1),
    Timer = #timer{id = holiday_dime_timer, timeout = Time * 1000, times = 1, m = ?MODULE, f = apply_timer, a = []},
    NewRole = role_timer:set(Timer, Role),
    NewRole.

apply_timer(Role = #role{m_holiday_dime = #m_holiday_dime{period = Period}}) ->
    case check_open(Role) of
        false ->
            set_activity_status(Period, ?activity_status_end, []);
        _ ->
            skip
    end,
    {ok, Role}.

%% 设置图标
set_activity_status(Period, Status, Args) ->
    case holiday_dime_data:get_icon(Period) of
        Icon when is_integer(Icon) ->
            activity_self:set_activity(Icon, Status, Args);
        _ -> skip
    end.

%% @doc 登陆处理
-spec login(#role{}) -> {ok, #role{}}.
login(Role = #role{m_holiday_dime = #m_holiday_dime{period = OldPeriod, end_time = OldEndTime}}) ->
    NewRole =
        case check_open(Role) of
            {ok, _} ->
                TRole = set_timer(Role, OldEndTime),
                set_activity_status(OldPeriod, ?activity_status_start, []),
                TRole;
            _ ->
                {Period, _StartTime, EndTime} = calc_period(Role),
                if
                    Period =:= 0 -> %% 活动未开启
                        NRole1 = #role{m_holiday_dime = MH1} = Role,
                        NewMH = MH1#m_holiday_dime{period = 0, end_time = 0, is_buy = ?false, award_list = [], ext = []},
                        NRole2 = NRole1#role{m_holiday_dime = NewMH},
                        set_activity_status(OldPeriod, ?activity_status_end, []),
                        NRole2;
                    OldPeriod =/= Period -> %% 换期
                        NRole1 = #role{m_holiday_dime = MH1} = Role,
                        NewMH = MH1#m_holiday_dime{period = Period, end_time = EndTime, is_buy = ?false, award_list = [], ext = []},
                        NRole2 = NRole1#role{m_holiday_dime = NewMH},
                        set_activity_status(OldPeriod, ?activity_status_end, []),
                        set_activity_status(Period, ?activity_status_start, []),
                        TRole = set_timer(NRole2, EndTime),
                        TRole;
                    true -> %% 当前正在开启中
                        TRole = set_timer(Role, OldEndTime),
                        set_activity_status(OldPeriod, ?activity_status_start, []),
                        TRole
                end
        end,
    push_base_info(NewRole),
    {ok, NewRole}.

%% @doc 升级处理
-spec level_up(#role{}, #role{}) -> {ok, #role{}}.
level_up(_OldRole, Role = #role{m_holiday_dime = #m_holiday_dime{period = OldPeriod, end_time = OldEndTime}}) ->
    NewRole =
        case check_open(Role) of
            {ok, _} ->
                TRole = set_timer(Role, OldEndTime),
                set_activity_status(OldPeriod, ?activity_status_start, []),
                TRole;
            _ ->
                {Period, _StartTime, EndTime} = calc_period(Role),
                if
                    Period =:= 0 -> %% 活动未开启
                        NRole1 = #role{m_holiday_dime = MH1} = Role,
                        NewMH = MH1#m_holiday_dime{period = 0, end_time = 0, is_buy = ?false, award_list = [], ext = []},
                        NRole2 = NRole1#role{m_holiday_dime = NewMH},
                        set_activity_status(OldPeriod, ?activity_status_end, []),
                        NRole2;
                    OldPeriod =/= Period -> %% 换期
                        NRole1 = #role{m_holiday_dime = MH1} = Role,
                        NewMH = MH1#m_holiday_dime{period = Period, end_time = EndTime, is_buy = ?false, award_list = [], ext = []},
                        NRole2 = NRole1#role{m_holiday_dime = NewMH},
                        set_activity_status(OldPeriod, ?activity_status_end, []),
                        set_activity_status(Period, ?activity_status_start, []),
                        TRole = set_timer(NRole2, EndTime),
                        TRole;
                    true -> %% 当前正在开启中
                        TRole = set_timer(Role, OldEndTime),
                        set_activity_status(OldPeriod, ?activity_status_start, []),
                        TRole
                end
        end,
    push_base_info(NewRole),
    {ok, NewRole}.

%% @doc 战力飞升礼包信息
-spec push_base_info(#role{}) -> ok.
push_base_info(#role{power = Power, m_holiday_dime = #m_holiday_dime{period = Period, award_list = AwardList, is_buy = BuyFlag, end_time = EndTime}}) ->
    AllAwardList = holiday_dime_data:award_list(Period),
    Fun = fun({Id, LimitPower, _}, Acc) ->
        case lists:keymember(Id, 1, AwardList) of
            false when Power >= LimitPower ->
                [{Id, ?holiday_dime_status_act} | Acc];
            _ ->
                Acc
        end
    end,
    CliInfo = lists:foldl(Fun, AwardList, AllAwardList),
    TrueTime = util:if_true(BuyFlag =:= ?true, 0, EndTime),
    sys_conn:pack_send(16651, {Period, BuyFlag, TrueTime, CliInfo}),
    ok.

%% @doc 领取战力飞升礼包奖励
-spec get_award(#role{}, pos_integer()) -> {ok, #role{}} | {false, binary()}.
get_award(Role = #role{power = Power, m_holiday_dime = MH = #m_holiday_dime{period = Period, award_list = AwardList, is_buy = BuyFlag}}, Id) ->
    case check_open(Role) of
        {ok, Period} ->
            case BuyFlag of
                ?true ->
                    {LimitPower, Award} = holiday_dime_data:get_award({Period, Id}),
                    case lists:keymember(Id, 1, AwardList) of
                        false when Power >= LimitPower ->
                            GL = format:val_to_gain(Award, holiday_dime_award),
                            case role_gain:do_notice(Role, GL) of
                                {ok, NRole} ->
                                    log:log_gain(GL, Role, NRole, util:fbin(?LS("运营活动_战力飞升礼包领奖"), []), util:fbin(?LS("id:~w"), [Id])),
                                    NewAwardList = lists:keystore(Id, 1, AwardList, {Id, ?holiday_dime_status_gain}),
                                    NRole1 = NRole#role{m_holiday_dime = MH#m_holiday_dime{award_list = NewAwardList}},
                                    push_base_info(NRole1),
                                    case check_open(NRole1) of
                                        false ->
                                            set_activity_status(Period, ?activity_status_end, []);
                                        _ ->
                                            skip
                                    end,
                                    {ok, NRole1};
                                _ ->
                                    {false, ?T("领取失败")}
                            end;
                        _ ->
                            {false, ?T("未满足领取条件")}
                    end;
                _ ->
                    {false, ?T("您尚未激活该礼包")}
            end;
        _ ->
            {false, ?T("活动未开启")}
    end.

%% @doc 激活
-spec fire(#role{}, map()) -> {ok, #role{}}.
fire(Role = #role{m_holiday_dime = MH = #m_holiday_dime{period = Period, is_buy = BuyFlag}}, Opt = #{sn := Sn, package_id := PackageId, money := Money}) ->
    case holiday_dime_data:get_charge_id(Period) of
        PackageId ->
            case BuyFlag of
                ?false ->
                    NRole1 = Role#role{m_holiday_dime = MH#m_holiday_dime{is_buy = ?true}},
                    push_base_info(NRole1),
                    {ok, NRole1};
                _ ->
                    {ok, NRole, _} = charge_lib:to_gold(Role, Opt),
                    log:log_assets(gold, Role, NRole, ?LS("运营活动_战力飞升礼包"), util:fbin("战力飞升礼包充值:money=~w,sn=~ts package_id=~w", [Money, Sn, PackageId])),
                    {ok, NRole}
            end;
        _ ->
            {ok, Role}
    end.

%% @doc 检查是否开启
-spec check_open(#role{}) -> {ok, pos_integer()} | false.
check_open(#role{m_holiday_dime = #m_holiday_dime{period = Period, end_time = EndTime, is_buy = BuyFlag, award_list = AwardList}}) ->
    Now = date:unixtime(),
    AllAwardList = holiday_dime_data:award_list(Period),
    Fun = fun({Id, _, _}) ->
        list_util:keyfind(Id, AwardList, ?holiday_dime_status_not) =:= ?holiday_dime_status_gain
    end,
    Flag = lists:all(Fun, AllAwardList),
    case (Period =/= 0 andalso EndTime > Now) orelse (BuyFlag =:= ?true andalso Flag =:= false) of
        true ->
            {ok, Period};
        _ ->
            false
    end.

%% 计算活动开启天数
calc_period(Role) ->
    Now = date:unixtime(),
    OpenTime = holiday_dime_data:period_list(),
    case is_open_time(OpenTime, Now, Role) of
        {true, Period, StartTime, EndTime} ->
            {Period, StartTime, EndTime};
        _ ->
            {0, 0, 0}
    end.

%% 判断是否为开启时间
is_open_time([], _Now, _Role) ->
    false;
is_open_time([{Period, StartTime, EndTime, OpenCond} | Other], Now, Role = #role{reg_time = RegTime}) ->
    case role_misc:check_open_cond(OpenCond, Role) of
        true ->
            Time1 = holiday_role:parse_time(StartTime, Role),
            Time2 = holiday_role:parse_time(EndTime, Role),
            %% 若有限制注册时间，则活动结束时间为限制的注册时间与原本时间的较小值
            Day = list_util:keyfind(reg_day_less, OpenCond, 0),
            Time3 = min(Time2, RegTime + ?day_s(Day)),
            case Now >= Time1 andalso Now =< Time2  of
                true when Day =/= 0 ->
                    {true, Period, Time1, Time3};
                true ->
                    {true, Period, Time1, Time2};
                _ ->
                    is_open_time(Other, Now, Role)
            end;
        _ ->
            is_open_time(Other, Now, Role)
    end.



