%%----------------------------------------------------
%% 积天豪礼
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(holiday_accumulate).
-export([
    init/0
    ,init_by_day/0
    ,login/1
    ,qry/2
    ,take/4
    ,zero_flush/2
    ,zero_flush/1
    ,fire/3
    ,init_award/1
]).
-export([
    holiday_accumulate_set/0
    ,gm_login/0
    ,gm_read_award/2
]).
-include("common.hrl").
-include("role.hrl").
-include("var.hrl").
-include("holiday_accumulate.hrl").
-include("holiday.hrl").
-include("log.hrl").
-include("gain.hrl").
-include("trigger.hrl").

%% @doc 设置版本号周期数，重新读奖励
gm_read_award(Role = #role{m_holiday_accumulate = Hc = #m_holiday_accumulate{}}, Period) ->
    NHc = Hc#m_holiday_accumulate{ver = 1, period = Period},
    NewRole = Role#role{m_holiday_accumulate = NHc},
    {ok, NewRole}.

%% @doc 执行全服操作 兼容旧数据
gm_login() ->
    role_group:apply(world, {?MODULE, login, []}).

%% @doc 热更前调用  在玩家登录前调用  保存活动积天豪礼信息
holiday_accumulate_set() ->
    case holiday_lib:get_open_holiday([?hd_1021_accumulate_day, ?hd_91021_accumulate_day, ?hd_991021_accumulate_day]) of
        #holiday{camp_id = CampId, bid = Bid, reward = Award} ->
            OPenSrvDay = date:open_srv_day() - 1,
            Period = OPenSrvDay div 15 + 1,
            sys_env:save(holiday_accumulate_info, {CampId, Bid, Period, Award, OPenSrvDay}),
            ?DEBUG("积天豪礼:~w", [sys_env:get(holiday_accumulate_info)]),
            ok;
        _ ->
            ?ERR("严重问题:积天豪礼执行脚本时没有旧数据", []),
            {false, ?T("严重问题:积天豪礼执行脚本时没有旧数据")}
    end.

%% @doc 新号初始化
init() -> #m_holiday_accumulate{period = 1, award = init_award(1)}.

%% 初始化奖励
init_award(Period) ->
    holiday_accumulate_data:get(Period).

%% @doc 旧号数据兼容 这里只加标识 登录的时候取数据
init_by_day() ->
    #m_holiday_accumulate{flag = ?true}.

%% @doc 登录
-spec login(#role{}) -> {ok, #role{}}.
login(Role = #role{m_holiday_accumulate = M = #m_holiday_accumulate{flag = Flag, award = OldAward}}) ->
    case Flag == ?true of
        true ->
            NowDay = date:open_srv_day() - 1,
            case sys_env:get(holiday_accumulate_info) of
                {CampId, Bid, Period, Award, OPenSrvDay} ->
                    {TypeDayT, TypeAccList} = holiday_lib:get_tv_val(CampId, Bid, Role),
                    TypeDay = min(TypeDayT + 1, 15),
                    case lists:keyfind(TypeDay, 1, TypeAccList) of
                        {_, Statue} when TypeDay >= 15 ->
                            NHC = #m_holiday_accumulate{period = Period, flag = ?false, award = Award, day = 15, day_state = Statue},
                            NRole = Role#role{m_holiday_accumulate = NHC},
                            {ok, NRole};
                        _ when TypeDay >= 15 ->
                            NHC = #m_holiday_accumulate{period = Period, flag = ?false, award = Award, day = 15, day_state = ?holiday_status_not},
                            NRole = Role#role{m_holiday_accumulate = NHC},
                            {ok, NRole};
                        {_, Statue} when NowDay > OPenSrvDay andalso Statue =/= ?holiday_status_not-> %% 隔天登录了 天数+1 状态为待激活
                            NHC = #m_holiday_accumulate{period = Period, flag = ?false, award = Award, day = TypeDay, day_state = ?holiday_status_not},
                            NRole = Role#role{m_holiday_accumulate = NHC},
                            {ok, NRole};
                        {_, Statue} when NowDay > OPenSrvDay-> %% 隔天登录了 由于锁数据时状态为0 天数不变 状态为待激活
                            NHC = #m_holiday_accumulate{period = Period, flag = ?false, award = Award, day = TypeDay, day_state = Statue},
                            NRole = Role#role{m_holiday_accumulate = NHC},
                            {ok, NRole};
                        {_, Statue} -> %% 同天登录了 天数+1 状态为待激活
                            NHC = #m_holiday_accumulate{period = Period, flag = ?false, award = Award, day = TypeDay, day_state = Statue},
                            NRole = Role#role{m_holiday_accumulate = NHC},
                            {ok, NRole};
                        _ ->
                            NHC = #m_holiday_accumulate{period = Period, flag = ?false, award = Award, day = TypeDay, day_state = ?holiday_status_not},
                            NRole = Role#role{m_holiday_accumulate = NHC},
                            {ok, NRole}
                    end;
                _ ->
                    ?ERR("积天豪礼在同步旧活动数据时，服务器未处理缓存数据:~w", [sys_env:get(holiday_accumulate_info)]),
                    %% @todo
                    NHC = case OldAward of
                              [] ->
                                  ?INFO("~ts积天豪礼修复数据:~w", [Role#role.name, M]),
                                  init();
                              _ ->
                                  M#m_holiday_accumulate{flag = ?false}
                          end,
                    NRole = Role#role{m_holiday_accumulate = NHC},
                    {ok, NRole}
            end;
        _ ->
            {ok, Role}
    end.

%% @doc 请求积天豪礼信息
-spec qry(#holiday{}, #role{}) -> {ok, #role{}}.
qry(#holiday{tbid = ?hd_1021_accumulate_day, end_time = EndTime, cli_reward = CliReward, item_effect = ItemEff}, #role{name = Name, m_holiday_accumulate = #m_holiday_accumulate{flag = ?true}}) ->
    Now = date:unixtime(),
    ?ERR("[~ts] 玩家积天豪礼旧数据未兼容", [Name]),
    {max(0, EndTime - Now), 0, [], ItemEff, [], CliReward, []};
qry(#holiday{tbid = ?hd_1021_accumulate_day, bid = Bid, end_time = EndTime, cli_reward = CliReward, item_effect = ItemEff},
    Role = #role{m_holiday_accumulate = #m_holiday_accumulate{day = Day, day_state = DayState, award = Reward}}) -> %% 积天豪礼
    Now = date:unixtime(),
    F = fun({Aim, _NeedCharge, Rewards, AimStr}, Acc) ->
        Status =
            if
                Aim == Day -> DayState;
                Aim < Day -> ?holiday_status_after;
                true -> ?holiday_status_not
            end,
        AimArgs = [],
        Data = {Aim, ?l2b(AimStr), Status, Rewards, AimArgs},
        [Data | Acc];
        (Unknow, Acc) ->
            ?ERR("[~ts]活动[Bid:~w]配置有误:~w", [Role#role.name, Bid, Unknow]),
            Acc
        end,
    RankList = [],
    AimList = lists:foldr(F, [], Reward),
    {max(0, EndTime - Now), 0, AimList, ItemEff, [], CliReward, RankList}.

%% @doc 领取奖励
-spec take(#holiday{}, #role{}, pos_integer(), pos_integer()) -> {ok, #role{}}.
take(#holiday{tbid = ?hd_1021_accumulate_day}, #role{m_holiday_accumulate = #m_holiday_accumulate{day_state = ?holiday_status_not}}, _, _) ->
    {error, ?T("未满足领取奖励条件")};
take(#holiday{tbid = ?hd_1021_accumulate_day}, #role{m_holiday_accumulate = #m_holiday_accumulate{day_state = ?holiday_status_after}}, _, _) ->
    {error, ?T("您已领取过该奖励了")};
take(#holiday{tbid = ?hd_1021_accumulate_day, bid = Bid}, Role = #role{m_holiday_accumulate = HC = #m_holiday_accumulate{day = Day, period = Period, day_state = ?holiday_status_act, award = Reward}}, _, _) ->
    case lists:keyfind(Day, 1, Reward) of
        {_Aim, _NeedCharge, Award, _AimStr} ->
            Gain = format:val_to_gain(Award, holiday_accumulate_take),
            case role_gain:do_notice(Role, Gain) of
                {ok, NRole} ->
                    log:log_gain(Gain, Role, NRole, ?LS("运营活动_积天豪礼"), util:fbin("周期:~w 天数:~w", [Period, Day])),
                    NHC = HC#m_holiday_accumulate{day_state = ?holiday_status_after},
                    NewRole = NRole#role{m_holiday_accumulate = NHC},
                    holiday:push_bid_can_reward(NewRole, Bid),
                    holiday_lib:push_holiday_one(NewRole, Bid),
                    {ok, <<>>, NewRole};
                {false, #gain{msg = Msg}} ->
                    {error, Msg}
            end;
        Err ->
            ?ERR("[~ts]无法领取奖励:~w", [Role#role.name, Err]),
            {error, <<>>}
    end.

%% @doc 充值触发
-spec fire(#holiday{}, #role{}, term()) -> {ok, #role{}}.
fire(#holiday{bid = Bid, tbid = ?hd_1021_accumulate_day},
    Role = #role{m_holiday_accumulate = MH = #m_holiday_accumulate{day = Day, award = Award, day_state = ?holiday_status_not, flag = ?false}},
    #evt_pay{info = #{money := Money}}) when Money > 0 ->
    case lists:keyfind(Day, 1, Award) of
        {_Aim, NeedCharge, _GetRewards, _AimStr} when Money >= NeedCharge ->
            NMH = MH#m_holiday_accumulate{day_state = ?holiday_status_act},
            NewRole = Role#role{m_holiday_accumulate = NMH},
            holiday:push_bid_can_reward(NewRole, Bid),
            holiday_lib:push_holiday_one(NewRole, Bid),
            {ok, NewRole};
        _ ->
            {ok, Role}
    end;
fire(_Holiday, Role, _Evt) ->
    {ok, Role}.

%% @doc 0点更新
zero_flush(Role = #role{m_holiday_accumulate = #m_holiday_accumulate{flag = ?true}}) -> Role;
zero_flush(Role = #role{m_holiday_accumulate = #m_holiday_accumulate{day_state = ?holiday_status_not}}) -> Role;
zero_flush(Role = #role{id = Rid, m_holiday_accumulate = HC = #m_holiday_accumulate{period = Period, day = Day, day_state = DayState, award = Rewards}}) ->
    case holiday_lib:get_open_holiday([?hd_1021_accumulate_day, ?hd_91021_accumulate_day, ?hd_991021_accumulate_day]) of
        #holiday{bid = Bid, title = Title} ->
            MaxDay = lists:max([Aim || {Aim, _, _, _} <- Rewards]),
            NewRole =
                case Day >= MaxDay of
                    true ->
                        NPeriod = Period + 1,
                        NHC = #m_holiday_accumulate{award = init_award(NPeriod), period = NPeriod, day = 1, day_state = ?holiday_status_not, ole_data = [HC]},
                        Role#role{m_holiday_accumulate = NHC};
                    _ ->
                        NHC = HC#m_holiday_accumulate{day_state = ?holiday_status_not, day = Day + 1},
                        Role#role{m_holiday_accumulate = NHC}
                end,
            ?DEBUG("DayState:~w", [DayState]),
            case DayState of
                ?holiday_status_act ->
                    case lists:keyfind(Day, 1, Rewards) of
                        {_Aim, _NeedCharge, GetRewards, _AimStr} ->
                            {Assets, Items} = format:split_assets_items(GetRewards),
                            Mail = {util:fbin(?T("~ts奖励补发"), [Title]), color:msg(?T("冒险者大人：\n这是您在~ts活动中未领取的奖励。请注意查收"), [{green, Title}]), Assets, Items, ?T("首充连充活动补发")},
                            mail:send(Rid, Mail);
                        _ ->
                            ok
                    end;
                _ ->
                    ok
            end,
            holiday:push_bid_can_reward(NewRole, Bid),
            holiday_lib:push_holiday_one(NewRole, Bid),
            NewRole;
        _ ->
            Role
    end.
zero_flush(Role = #role{m_holiday_accumulate = #m_holiday_accumulate{flag = ?true}}, #holiday{tbid = ?hd_1021_accumulate_day}) ->
    ?DEBUG("DayState", []),
    Role;
zero_flush(Role = #role{m_holiday_accumulate = #m_holiday_accumulate{day_state = ?holiday_status_not}}, #holiday{tbid = ?hd_1021_accumulate_day}) ->
    ?DEBUG("DayState", []),
    Role;
zero_flush(Role = #role{id = Rid, m_holiday_accumulate = HC = #m_holiday_accumulate{period = Period, day = Day, day_state = DayState, award = Rewards}}, #holiday{bid = Bid, title = Title, tbid = ?hd_1021_accumulate_day}) ->
    MaxDay = lists:max([Aim || {Aim, _, _, _} <- Rewards]),
    NewRole =
    case Day >= MaxDay of
        true ->
            NPeriod = Period + 1,
            NHC = #m_holiday_accumulate{award = init_award(NPeriod), period = NPeriod, day = 1, day_state = ?holiday_status_not, ole_data = [HC]},
            Role#role{m_holiday_accumulate = NHC};
        _ ->
            NHC = HC#m_holiday_accumulate{day_state = ?holiday_status_not, day = Day + 1},
            Role#role{m_holiday_accumulate = NHC}
    end,
    ?DEBUG("DayState:~w", [DayState]),
    case DayState of
        ?holiday_status_act ->
            case lists:keyfind(Day, 1, Rewards) of
                {_Aim, _NeedCharge, GetRewards, _AimStr} ->
                    {Assets, Items} = format:split_assets_items(GetRewards),
                    Mail = {util:fbin(?T("~ts奖励补发"), [Title]), color:msg(?T("冒险者大人：\n这是您在~ts活动中未领取的奖励。请注意查收"), [{green, Title}]), Assets, Items, ?T("首充连充活动补发")},
                    mail:send(Rid, Mail);
                _ ->
                    ok
            end;
        _ ->
            ok
    end,
    holiday:push_bid_can_reward(NewRole, Bid),
    holiday_lib:push_holiday_one(NewRole, Bid),
    NewRole;
zero_flush(Role, _) -> Role.
