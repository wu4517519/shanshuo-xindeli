%%----------------------------------------------------
% 7日目标相关
%% @author yzq
%%----------------------------------------------------
-module(day_goals).
-export([
    init/0
    ,init_old/0
    ,login/1
    ,info/1
%%    ,info_quest/1
    ,get_award/3
    ,push/1
    ,push_quest/1
    ,do_ref2/4
    ,zero_flush/1
    ,gm_open/1
    ,gm_reset/1

    ,do_bug_ref/0
    ,do_bug_ref/1

    ,do_ref_quest/0
    ,do_ref_quest/1
    ,do_ref_quest2/1

    ,reward_2020_04_04/1
]).

-include("common.hrl").
-include("role.hrl").
-include("log.hrl").
-include("gain.hrl").
-include("day_goals.hrl").
-include("assets.hrl").
-include("quest.hrl").
-include("trigger.hrl").
-include("activity.hrl").
-include("var.hrl").
-include("vip.hrl").
-include("role_misc.hrl").

%% @doc 重置任务
do_ref_quest(Role = #role{m_day_goals = #m_day_goals{grow_list = GrowListT, period = Period}}) ->
    NRole = #role{m_day_goals = MDayGoals = #m_day_goals{grow_list = GrowList}} = del_quest(GrowListT, Role),
    NewGrowList1 = quest_revise:do_list(NRole, day_goals, GrowList),
    NewGrowList2 = add_new(NewGrowList1, NRole, Period),
    {NewGrowList, NRole2} = load_quest(NewGrowList2, [], day_goals, NRole),
    NewRole = NRole2#role{m_day_goals = MDayGoals#m_day_goals{grow_list = NewGrowList}},
    {ok, NewRole}.
do_ref_quest() ->
    role_group:apply(world, {?MODULE, do_ref_quest, []}).

do_ref_quest2(Role = #role{reg_time = RegTime, m_day_goals = M = #m_day_goals{grow_list = GrowListT, period = Period, old_data = OldData}}) ->
    NRole = #role{m_day_goals = MDayGoals} = del_quest(GrowListT, Role),
    {_, Day} = get_period(RegTime),
    NewRole = NRole#role{m_day_goals = MDayGoals#m_day_goals{period_day = Day, grow_list = [], old_data = [M | OldData]}},
    set_activity_status(Period, ?activity_status_end, []),
    {ok, NewRole}.

%% @doc 处理七日目标登陆任务&充值任务 2019.1.31
do_bug_ref() ->
    role_group:apply(world, {?MODULE, do_bug_ref, []}).
do_bug_ref(Role = #role{id = RoleId = {_, Sid}, reg_time = RegTime, m_day_goals = MDayGoals = #m_day_goals{charge = AllCharge, welfare_list = WelfareList, period = Period, old_data = OldData}}) when Period == ?day_goals_period_2 ->
    IsRef = list_util:keyfind(is_ref, OldData, ?false),
    case IsRef == ?false andalso lists:member(Sid, [<<"dev_1">>, <<"dev_2">>, <<"local_1">>, <<"symlf_1">>, <<"symlf_2">>, <<"symlf_3">>, <<"symlf_4">>, <<"symlf_5">>, <<"symlf_6">>, <<"symlf_7">>, <<"symlf_8">>, <<"symlf_9">>, <<"symlf_10">>, <<"symlf_11">>]) of
        true ->
            Date = date:unixtime(),
            DayT = date:day_diff(RegTime, Date),
            Day = DayT rem 7 + 1,

            RegZeroTime = date:unixtime({zero, RegTime}),
            StarTime = RegZeroTime + ?day_s(7),
            EndTime = date:datetime_to_seconds({2019, 1, 31, 5, 55, 0}),

            AddCharge = charge_lib:calc_charge(RoleId, StarTime, EndTime) * 10,
            NewAllCharge = AllCharge + AddCharge,
            AllRmb = util:ceil(NewAllCharge * 0.1),
            Fun = fun({DayTemp, Id, Status, TargetVal, Value}, Acc) ->
                case day_goals_data:get_welfare_condition(Id) of
                    _ when Status =/= 0 ->
                        [{DayTemp, Id, Status, TargetVal, Value}|Acc];
                    [{login, _}|_] when DayTemp =< Day ->
                        [{DayTemp, Id, 1, TargetVal, 1}|Acc];
                    [{charge_rmb, NeedRmb}|_] when AllRmb >= NeedRmb ->
                        [{DayTemp, Id, 1, NeedRmb, NeedRmb}|Acc];
                    [{charge_rmb, NeedRmb}|_] ->
                        [{DayTemp, Id, 0, NeedRmb, AllRmb}|Acc];
                    _ ->
                        [{DayTemp, Id, Status, TargetVal, Value}|Acc]
                end
            end,
            NewWelfareList = lists:foldl(Fun, [], WelfareList),
            NewOldData = [{is_ref, ?true} | OldData],
            NRole = Role#role{m_day_goals = MDayGoals#m_day_goals{charge = NewAllCharge, welfare_list = NewWelfareList, old_data = NewOldData}},

            ?INFO("[~ts]id:~w 执行七日目标登陆任务修复成功后, 增加充值数:~w", [Role#role.name, RoleId, AddCharge]),
            push_quest(NRole),
            {ok, NRole};
        _ ->
            {ok, Role}
    end;
do_bug_ref(Role) ->
    {ok, Role}.

%% 修正开启第七期的时候，数据的残留问题
do_revise_charge(Role = #role{id = RoleId, misc = #role_misc{reg_zero_time = RegZeroTime}, m_day_goals = MDayGoals = #m_day_goals{period = 7, grow_list = []}}) ->
    Now = date:unixtime(),
    StartTime = RegZeroTime + 6 * 7 * 86400,
    AddCharge = charge_lib:calc_charge(RoleId, StartTime, Now),
    {true, Role#role{m_day_goals = MDayGoals#m_day_goals{num = 0, charge = util:uround(AddCharge * 10)}}};
do_revise_charge(Role) ->
    {false, Role}.
%% @doc 初始化
init_old() -> #m_day_goals{}.
init() ->
    EndTime = date:unixtime()+date:now_diff(day_goals_data:get_const(over_time)-1, {23, 59, 59}),
    {WelfareList, GrowList, PriceList} = do_init(?day_goals_period_1),
    #m_day_goals{end_time = EndTime, welfare_list = WelfareList, grow_list = GrowList, price_list = PriceList, period = ?day_goals_period_1}.
do_init(Period) -> do_init(date:unixtime(), Period).
%%特殊处理第一期 某个时间戳之后的开的新服去掉每日累充 2020 4.2. 11:00::00
do_init(RegTime, Period = ?day_goals_period_1) ->
    NewWelfareListT = day_goals_data:get_welfare_list(Period),
    NewWelfareList = [{DayT, IdT, CondT} || {DayT, IdT, CondT, Limit} <- NewWelfareListT, check_limit_req(RegTime, Limit), check_charge_rmb(CondT)],
    WelfareList = [{Day1, Id1, 0, util:if_true(Type =:= login, 1, TargetVal), 0}||{Day1, Id1, [{Type, TargetVal} | _]}<- NewWelfareList],
    GrowList = day_goals_data:get_grow(Period),
    PriceList = [{Id3, 0}||Id3<-day_goals_data:get_price_list(Period)],
    {WelfareList, GrowList, PriceList};
do_init(RegTime, Period) ->
    NewWelfareListT = day_goals_data:get_welfare_list(Period),
    NewWelfareList = [{DayT, IdT, CondT} || {DayT, IdT, CondT, Limit} <- NewWelfareListT, check_limit_req(RegTime, Limit)],
    WelfareList = [{Day1, Id1, 0, util:if_true(Type =:= login, 1, TargetVal), 0}||{Day1, Id1, [{Type, TargetVal} | _]}<- NewWelfareList],
    GrowList = day_goals_data:get_grow(Period),
    PriceList = [{Id3, 0}||Id3<-day_goals_data:get_price_list(Period)],
    {WelfareList, GrowList, PriceList}.

%%检测是否有累充
check_charge_rmb(CondT) ->
    LimitTime = date:parse_time(?limit_day_goals_charge_date),
    OpenTimestamp = sys_env:get(open_timestamp),
    case OpenTimestamp < LimitTime of
        true ->
            true;
        _ ->
            case lists:keyfind(charge_rmb, 1, CondT) of
                {charge_rmb, _} ->
                    false;
                _ ->
                    true
            end
    end.

%% 当配置更改的时候，重置结束时间
get_end_time(RegTime, Period) ->
    {_, Time} = date:seconds_to_datetime(RegTime),
    N = (day_goals_data:get_const(over_time)) * Period - 1,
    DiffTime = N * 86400 + calendar:time_to_seconds({23, 59, 59}) - calendar:time_to_seconds(Time),
    ?DEBUG("七日目标:~w", [N]),
    RegTime+DiffTime.

%% @doc GM 七日目标重置
gm_reset(Role = #role{reg_time = RegTime}) ->
    EndTime = get_end_time(RegTime, 1),
    {WelfareList, GrowList, PriceList} = do_init(RegTime, ?day_goals_period_1),
    Role#role{m_day_goals = #m_day_goals{period = 1, end_time = EndTime, welfare_list = WelfareList, grow_list = GrowList, price_list = PriceList}}.

%% @doc GM 七日目标全开
gm_open(Role = #role{m_day_goals = MDayGoals = #m_day_goals{welfare_list = WelfareList, grow_list = GrowList}}) ->
    NewRegTime = date:unixtime() - ?day_s * 6 ,
    NewEndTime = get_end_time(NewRegTime, 1),
    NewWelfareList = [{Day1, Id1, 1, TargetVal, Val}||{Day1, Id1, _, TargetVal, Val}<-WelfareList],
    NewGrowList = [GrowData#grow_data{status = 1}||GrowData<-GrowList],
    Role#role{reg_time = NewRegTime, m_day_goals = MDayGoals#m_day_goals{period = 1, old_data = [], end_time = NewEndTime,welfare_list = NewWelfareList, grow_list= NewGrowList}}.

%% 获取活动第几期
get_period(RegTime) ->
    Date = date:unixtime(),
    Day = date:day_diff(RegTime, Date),
    Period = min((Day) div 7 + 1, ?day_goals_period_7),
    {Period, Day rem 7 + 1}.

%% @doc 定时结束处理
zero_flush(Role = #role{reg_time = RegTime,assets = #assets{vip_exp = VipExp}, m_day_goals = MDayGoals = #m_day_goals{
    welfare_list = WelfareList, grow_list = OldGrowList, period = OldPeriod, old_data2 = OldData2, new_grow_list = OldNewGrowList}}) ->

    Date = date:unixtime(),
%%    Day = date:day_diff(RegTime, Date) + 1,
    {Period, Day} = get_period(RegTime),
    EndTime = get_end_time(RegTime, Period),
    ?DEBUG("七日目标0点更新 ~w", [OldPeriod]),
    NewFlag = lists:member(Period, day_goals_new_data:period_list()), %% 是否开启新版
    if
        OldPeriod > Period ->
            %% 期数大于当前期数 代表活动已结算
            set_activity_status(Period, ?activity_status_end, []),
            {ok, Role};
        OldPeriod =/= Period->
            %% 期数更替
            if
                NewFlag =:= true andalso OldGrowList =/= [] ->
                    %% 旧->新 期数小于当前期数 并且新版存在，开启新版活动
                    set_activity_status(OldPeriod, ?activity_status_end, []),
                    {NRole, NewOldData} = reissue_award(Role, Day),
                    NRole2 = del_quest(OldGrowList, NRole),
                    NewRole = NRole2#role{m_day_goals = #m_day_goals{old_data = NewOldData, old_data2 = OldData2, charge = 0, end_time = EndTime, period = Period, period_day = Day}},
                    {ok, NewRole};
                NewFlag =:= true ->
                    %% 新 -> 新
                    set_activity_status(Period, ?activity_status_end, []),
                    {ok, Role};
                NewFlag =:= false andalso OldNewGrowList =/= [] ->
                    %% 新->旧
                    {NRole, _} = day_goals_new:reissue_award(Role, 1),
                    NRole2 = #role{m_day_goals = NewMDayGoals} = day_goals_new:del_quest(OldNewGrowList, NRole),
                    {NewWelfareList, GrowList, PriceList} = do_init(RegTime, Period),
                    NewRole = NRole2#role{m_day_goals = NewMDayGoals#m_day_goals{period = Period, period_day = Day, charge = 0, end_time = EndTime, welfare_list = NewWelfareList, grow_list = GrowList, price_list = PriceList}},
                    day_goals_new:set_activity_status(OldPeriod, ?activity_status_end, []),
                    login(NewRole);
                true ->
                    %% 旧-> 旧
                    set_activity_status(OldPeriod, ?activity_status_end, []),
                    {NRole, NewOldData} = reissue_award(Role, Day),
                    NRole2 = del_quest(OldGrowList, NRole),
                    {NewWelfareList, GrowList, PriceList} = do_init(RegTime, Period),
                    NewRole = NRole2#role{m_day_goals = #m_day_goals{old_data = NewOldData, old_data2 = OldData2, charge = 0, end_time = EndTime, welfare_list = NewWelfareList, grow_list = GrowList, price_list = PriceList, period = Period, period_day = Day}},
                    login(NewRole)
            end;
        OldGrowList =:= [] andalso NewFlag =:= true ->
            %% 此时在同一期里面，已经开了新版的，就不处理旧版的了
            set_activity_status(Period, ?activity_status_end, []),
            {ok, Role};
        Date >= EndTime ->
            set_activity_status(Period, ?activity_status_end, []),
            {NRole, NewOldData} = reissue_award(Role, Day),
            NRole2 = del_quest(OldGrowList, NRole),
            {ok, NRole2#role{m_day_goals = #m_day_goals{old_data = NewOldData, old_data2 = OldData2, period = Period+1}}};
        true ->
            set_activity_status(Period, ?activity_status_start, []),
            DayWelfare = lists:filter(fun({DayT, _IdT, Sattus, _, _}) -> DayT == Day andalso Sattus == 0;
                                          (_) -> false
                                      end, WelfareList),
            NewWelfareList = do_ref(DayWelfare, WelfareList, VipExp),
            NewRole = Role#role{m_day_goals = MDayGoals#m_day_goals{welfare_list = NewWelfareList, end_time = EndTime}},
            {ok, NewRole}
    end.

get_period_name(1) -> ?T("七日目标");
get_period_name(4) -> ?T("华彩绘章");
get_period_name(7) -> ?T("星梦奇缘");
get_period_name(_) -> ?T("七日目标1").
do_award_2020_4_4(Role = #role{m_day_goals = MDayGoals = #m_day_goals{period = Period, grow_list = GrowList, welfare_list = WelfareList, num = Num}}, 7) ->
    WelfFun = fun({Day, WelfareId, 0, TargetVal, Val}, {AccItem, NWelfareList, Acc2}) ->
        case day_goals_data:get_welfare_condition(WelfareId) of
            [{login,Day}|_] ->
                {_, AwardList} = day_goals_data:get_award1(WelfareId),
                NewAccItem = item_lib:merge(AwardList, AccItem),
                {NewAccItem, lists:keyreplace(WelfareId, 2, NWelfareList, {Day, WelfareId, 2, TargetVal, Val}), [WelfareId | Acc2]};
            _ ->
                {AccItem, NWelfareList, Acc2}
        end;
        (_, DataT) ->
            DataT
    end,
    {WelfareItem, NewWelfareList, DoWelfareIds} = lists:foldl(WelfFun, {[], WelfareList, []}, WelfareList),

    GrowFun = fun(G = #grow_data{goal_id = GrowId, status = 0}, {AccItem, NumT, NGrowList, Acc2}) ->
        {_, AwardList} = day_goals_data:get_award1(GrowId),
        NewAccItem = item_lib:merge(AwardList, AccItem),
        NGrowListT = lists:keyreplace(GrowId, #grow_data.goal_id, NGrowList, G#grow_data{status = 2}),
        {NewAccItem, NumT+1, NGrowListT, [GrowId | Acc2]};
        (_, DataT) ->
            DataT
    end,
    {GrowItem, NewNum, NewGrowList, DoGrowIds} = lists:foldl(GrowFun, {[], Num, GrowList, []}, GrowList),
    MailItem = item_lib:merge(WelfareItem ++ GrowItem, []),
    NRole =
        case MailItem of
            [_ | _] ->
                {Assets, Items} = format:split_assets_items(MailItem),
                PeriodName = get_period_name(Period),
                Msg = util:fbin(?T("尊敬的玩家：\n      您好，为表达对全国各族人民抗击新冠肺炎疫情斗争牺牲烈士和逝世同胞的深切哀悼，响应国务院全国停止公共娱乐活动号召，游戏已于4月4日暂停服务一日，因您的角色在4月4日处于（~ts）活动期最后一天，现为您补发由于暂停服务而无法完成的进度奖励，请查收，祝游戏愉快。"), [PeriodName]),                {ok, RoleT} = mail:add(Role, {?T("活动补发邮件"), Msg, Assets, Items, Msg, ?day_s + date:unixtime()}),
                RoleT;
            _ ->
                Role
        end,
    ?INFO("[~ts] 七日目标数据福利任务补发的id为:~w, 成长任务补发的id为:~w, 邮件内容为:~w", [Role#role.name, DoWelfareIds, DoGrowIds, MailItem]),
    NewMDayGoals = MDayGoals#m_day_goals{grow_list = NewGrowList, welfare_list = NewWelfareList, num = max(100, NewNum)},
    NRole1 = NRole#role{m_day_goals = NewMDayGoals},
    var:set_var(NRole1, other, ?var_other_2020_4_4_flag, ?true);
do_award_2020_4_4(Role = #role{m_day_goals = MDayGoals = #m_day_goals{grow_list = GrowList, welfare_list = WelfareList, period = Period}}, _) ->
    QList = [{1,12010}, {1, 12020}, {1, 12030}, {4, 44010}, {4, 44020}, {4, 44030}, {4, 44040}, {4, 44050}, {4, 44060}, {4, 49010}, {4, 49020}, {4, 49030}, {4, 49040}, {4, 49050}, {4, 49060}, {7, 72010}, {7, 72020}, {7, 72030}, {7, 72040}, {7, 72050}, {7, 72060}, {7, 73010}, {7, 73020}, {7, 73030}, {7, 73040}, {7, 73050}, {7, 73060}],
    WelfFun = fun({Day, WelfareId, 0, TargetVal, Val}, {Acc, NWelfareList}) ->
        case day_goals_data:get_welfare_condition(WelfareId) of
            [{login,Day}|_] ->
                {[WelfareId | Acc], lists:keyreplace(WelfareId, 2, NWelfareList, {Day, WelfareId, 1, TargetVal, Val})};
            _ ->
                {Acc, NWelfareList}
        end;
        (_, DataT) ->
            DataT
    end,
    {DoWelfareIds, NewWelfareList} = lists:foldl(WelfFun, {[], WelfareList}, WelfareList),

    GrowFun = fun(G = #grow_data{goal_id = GrowId, status = 0}, {Acc, NGrowList}) ->
        case lists:member({Period, GrowId}, QList) of
            true ->
                NGrowListT = lists:keyreplace(GrowId, #grow_data.goal_id, NGrowList, G#grow_data{status = 1}),
                {[{Period, GrowId} | Acc], NGrowListT};
            _ ->
                {Acc, NGrowList}
        end;
        (_, DataT) ->
            DataT
    end,
    {DoGrowIds, NewGrowList} = lists:foldl(GrowFun, {[], GrowList}, GrowList),
    NewMDayGoals = MDayGoals#m_day_goals{grow_list = NewGrowList, welfare_list = NewWelfareList},
    NRole1 = Role#role{m_day_goals = NewMDayGoals},
    ?INFO("[~ts] 七日目标数据福利任务修正的id为:~w, 成长任务修正的id为:~w", [Role#role.name, DoWelfareIds, DoGrowIds]),
    var:set_var(NRole1, other, ?var_other_2020_4_4_flag, ?true).

%% @doc 2020.04.04补偿处理
reward_2020_04_04(Role) ->
    Role1 = do_2020_04_04(Role),
    Role2 = day_goals_new:do_2020_04_04(Role1),
    {ok, Role2}.
do_2020_04_04(Role = #role{reg_time = RegTime, m_day_goals = #m_day_goals{period = Period}}) ->
    Now = date:unixtime(),
    IsDd20200404 = var:get_var(Role, other, ?var_other_2020_4_4_flag, ?false),
    case Now >= 1586016000 andalso Now < 1586102400 andalso (IsDd20200404 == ?false) of
%%    case Now >= 1585986364 andalso Now < 1586102400 andalso (IsDd20200404 == ?false) of
        true ->
            RegDay = date:day_diff(RegTime, Now) + 1,
            RegDayList = [{1, 2, 8}, {4, 23, 29}, {7, 44, 50}],
            case [{Min, Max} || {PeriodT, Min, Max} <- RegDayList, RegDay >= Min andalso RegDay =< Max andalso PeriodT == Period] of
                [{_, RegDay} | _] ->
                    ?INFO("[~ts] 七日目标补发为补发第7天，注册天数为:~w, 旧周期数据为:~w", [Role#role.name, RegDay, Period]),
                    do_award_2020_4_4(Role, 7);
                [{_, _}|_] ->
                    ?INFO("[~ts] 七日目标补发为补发1-6天的奖励，注册天数为:~w, 旧周期数据为:~w", [Role#role.name, RegDay, Period]),
                    do_award_2020_4_4(Role, 6);
                _ ->
                    case lists:member(Period, [1,4,7]) of
                        true ->
                            ?INFO("[~ts] 注册天数不对，没有进行补发，注册天数为:~w, 旧周期数据为:~w", [Role#role.name, RegDay, Period]),
                            var:set_var(Role, other, ?var_other_2020_4_4_flag, ?true);
                        _ ->
                            ?INFO("[~ts] 周期不符合旧七日目标, 无视掉, 注册天数为:~w, 旧周期数据为:~w", [Role#role.name, RegDay, Period]),
                            Role
                    end
            end;
        _ -> Role
    end.

%% @doc 登录处理
login(Role = #role{reg_time = RegTime,assets = #assets{vip_exp = VipExp}, m_day_goals = MDayGoals = #m_day_goals{grow_list = GrowList,
    welfare_list = WelfareList, price_list = PriceList, period = OldPeriod, new_grow_list = OldNewGrowList, old_data2 = OldData2}}) ->

    {Period, Day} = get_period(RegTime),

    EndTime = get_end_time(RegTime, Period),
    ?DEBUG("七日目标:~w", [{EndTime, Period, Day}]),
    Date = date:unixtime(),
    NewFlag = lists:member(Period, day_goals_new_data:period_list()), %% 是否开启新版
    if
        OldPeriod > Period ->
            %% 期数大于当前期数 代表活动已结算
            {ok, Role};
        OldPeriod =/= Period ->
            %% 期数更替
            if
                NewFlag =:= true andalso GrowList =/= [] ->
                    %% 旧->新 期数小于当前期数 并且新版存在，开启新版活动
                    {NRole, NewOldData} = reissue_award(Role, Day),
                    NewRole = NRole#role{m_day_goals = #m_day_goals{old_data = NewOldData, old_data2 = OldData2, charge = 0, end_time = EndTime, period = Period, period_day = Day}},
                    {ok, NewRole};
                NewFlag =:= true ->
                    %% 新 -> 新
                    {ok, Role};
                NewFlag =:= false andalso OldNewGrowList =/= [] ->
                    %% 新->旧
                    {NRole = #role{m_day_goals = NewMDayGoals}, _} = day_goals_new:reissue_award(Role, 1),
                    {NewWelfareList, NewGrowList, NewPriceList} = do_init(RegTime, Period),
                    NewRole = NRole#role{m_day_goals = NewMDayGoals#m_day_goals{period = Period, end_time = EndTime, charge = 0, welfare_list = NewWelfareList, grow_list = NewGrowList, price_list = NewPriceList}},
                    login(NewRole);
                true ->
                    %% 旧-> 旧
                    set_activity_status(OldPeriod, ?activity_status_end, []),
                    {NRole, NewOldData} = reissue_award(Role, Day),
                    {NewWelfareList, NewGrowList, NewPriceList} = do_init(RegTime, Period),
                    NewRole = NRole#role{m_day_goals = #m_day_goals{old_data = NewOldData, old_data2 = OldData2, charge = 0, end_time = EndTime, welfare_list = NewWelfareList, grow_list = NewGrowList, price_list = NewPriceList, period = Period, period_day = Day}},
                    login(NewRole)
            end;
        GrowList =:= [] andalso NewFlag =:= true ->
            {ok, Role};
        Date > EndTime ->
            %% 没有新配置的期数数据的时候，会走到这里来，让旧期数大于新期
            {NRole, NewOldData} = reissue_award(Role, Day),
            {ok, NRole#role{m_day_goals = #m_day_goals{period = Period + 1, old_data = NewOldData, old_data2 = OldData2}}};
        true ->
%%            Day = (date:day_diff(RegTime, Date)) rem (7*Period) + 1,
            NRoleT = del_quest(GrowList, Role),
            {ReviseFlag, NRole0 = #role{m_day_goals = NewMDayGoals}} = do_revise_charge(NRoleT),
            set_activity_status(Period, ?activity_status_start, []),
            NewWelfareList2 = add_new_welfare(NRoleT, Period, WelfareList),
            DayWelfare = lists:filter(fun({DayT, _IdT, Status, _, _}) -> DayT == Day andalso Status == 0         %% 筛选出当天的福利进行更新操作
                                      end, NewWelfareList2),
            NewWelfareList3 = do_ref(DayWelfare, NewWelfareList2, VipExp),
            NewWelfareList = do_revise_welfare(ReviseFlag, NewWelfareList3, NRole0),
            NewGrowList1 = quest_revise:do_list(NRole0, day_goals, GrowList),
            NewGrowList2 = add_new(NewGrowList1, NRole0, Period),
            {NewGrowList, NRole} = load_quest(NewGrowList2, [], day_goals, NRole0),
            NewPriceList = reset_price(PriceList, Period),
            NewRole = NRole#role{m_day_goals = NewMDayGoals#m_day_goals{end_time = EndTime, welfare_list = NewWelfareList, grow_list = NewGrowList, price_list = NewPriceList}},
            {ok, NewRole}
    end.
add_new_welfare(Role, Period = ?day_goals_period_1, WelfareList) ->
    NewWelfareListT = day_goals_data:get_welfare_list(Period),
    NewWelfareList = [{DayT, IdT, CondT} || {DayT, IdT, CondT, Limit} <- NewWelfareListT, check_limit_req(Role, Limit), check_charge_rmb(CondT)],
    Fun = fun({Day, Id, [{Type, TargetVal} | _]}, Acc) ->
        case lists:keyfind(Id, 2, WelfareList) of
            false ->
                [{Day, Id, 0, util:if_true(Type =:= login, 1, TargetVal), 0}|Acc];
            {_DayT, _Id, Status} ->
                [{Day, Id, Status, util:if_true(Type =:= login, 1, TargetVal), 0}|Acc];
            {_DayT, _Id, Status, _TargetVal, Val} ->
                [{Day, Id, Status, util:if_true(Type =:= login, 1, TargetVal), Val}|Acc]
        end
          end,
    lists:foldl(Fun, [], NewWelfareList);
add_new_welfare(Role, Period, WelfareList) ->
    NewWelfareListT = day_goals_data:get_welfare_list(Period),
    NewWelfareList = [{DayT, IdT, CondT} || {DayT, IdT, CondT, Limit} <- NewWelfareListT, check_limit_req(Role, Limit), check_charge_rmb(CondT)],
    Fun = fun({Day, Id, [{Type, TargetVal} | _]}, Acc) ->
        case lists:keyfind(Id, 2, WelfareList) of
            false ->
                [{Day, Id, 0, util:if_true(Type =:= login, 1, TargetVal), 0}|Acc];
            {_DayT, _Id, Status} ->
                [{Day, Id, Status, util:if_true(Type =:= login, 1, TargetVal), 0}|Acc];
            {_DayT, _Id, Status, _TargetVal, Val} ->
                [{Day, Id, Status, util:if_true(Type =:= login, 1, TargetVal), Val}|Acc]
        end
    end,
    lists:foldl(Fun, [], NewWelfareList).
check_limit_req(_Role, undefined) -> true;
check_limit_req(#role{reg_time = RegTime}, Limit) -> check_limit_req(RegTime, Limit);
check_limit_req(_RegTime, undefined) -> true;
check_limit_req(RegTime, {'>=', Limit}) when is_integer(RegTime) andalso RegTime >= Limit -> true;
check_limit_req(RegTime, {'=<', Limit}) when is_integer(RegTime) andalso RegTime =< Limit -> true;
check_limit_req(RegTime, {'<', Limit}) when is_integer(RegTime) andalso RegTime < Limit -> true;
check_limit_req(RegTime, {'>', Limit}) when is_integer(RegTime) andalso RegTime > Limit -> true;
check_limit_req(_RegTime, _Limit) -> false.

set_activity_status(?day_goals_period_4, Status, Arge) ->
    activity_self:set_activity(?activity_first_day_goals4, Status, Arge);
set_activity_status(?day_goals_period_3, Status, Arge) ->
    activity_self:set_activity(?activity_first_day_goals3, Status, Arge);
set_activity_status(?day_goals_period_2, Status, Arge) ->
    activity_self:set_activity(?activity_first_day_goals2, Status, Arge);
set_activity_status(?day_goals_period_7, Status, Arge) ->
    activity_self:set_activity(?activity_first_day_goals7, Status, Arge);
set_activity_status(_Period, Status, Arge) ->
    activity_self:set_activity(?activity_first_day_goals, Status, Arge).

add_new(NewGrowList, Role, Period) ->
    GrowList = day_goals_data:get_grow(Period),
    add_new2(GrowList, NewGrowList, [], Role).
add_new2([], _NewGrowList, L, _Role) ->
    L;
add_new2([Grow = #grow_data{day = NewDay, goal_id = GrowId, progress = Progress, target_type = TargetType}|GrowList], NewGrowList, L, Role) ->
    case lists:keyfind(GrowId, #grow_data.goal_id, NewGrowList) of
        false ->
            Progress1 = reset_progress_val(Role, Progress, GrowId),
            Finish = case [false || #quest_progress{finish = ?false} <- Progress1] of
                         [] -> ?true;
                         _ -> ?false
                     end,
            NewGrow = Grow#grow_data{progress = Progress1, status = Finish},
            add_new2(GrowList, NewGrowList, [NewGrow|L], Role);
        Temp = #grow_data{} ->  %% 任务修正时已对进度进行同步
            NewTemp = Temp#grow_data{day = NewDay, target_type = TargetType},
            add_new2(GrowList, NewGrowList, [NewTemp|L], Role);
        _ ->
            ?ERR("无法添加新七日任务的情况 ~w ~w", [GrowId, NewGrowList]),
            add_new2(GrowList, NewGrowList, L, Role)
    end.

reset_price(PriceList, Period) ->
    OldPriceList = [OId3 ||{OId3, _} <- PriceList],
    NewPriceList = [{Id3, 0}||Id3<-(day_goals_data:get_price_list(Period) -- OldPriceList)],
    NewPriceList ++ PriceList.

%% @doc 未领取奖励补发，补发完结束时间置0
reissue_award(Role = #role{m_day_goals = #m_day_goals{price_list = L, period = Period, old_data = OldData, num = Num, grow_list = GrowList, welfare_list = WelfareList, finish_list = FinishList}}, NewDay) ->
    WelfFun = fun({Day, WelfareId, 1, TargetVal, Val}, {AccItem, NWelfareList}) ->
            {_, AwardList} = day_goals_data:get_award1(WelfareId),
            NewAccItem = item_lib:merge(AwardList, AccItem),
            {NewAccItem, lists:keyreplace(WelfareId, 2, NWelfareList, {Day, WelfareId, 2, TargetVal, Val})};
        (_, DataT) ->
            DataT
        end,
    {WelfareItem, NewWelfareList} = lists:foldl(WelfFun, {[], WelfareList}, WelfareList),
    GrowFun = fun(G = #grow_data{goal_id = GrowId, status = ?true}, {AccItem, NumT, NGrowList}) ->
            {_, AwardList} = day_goals_data:get_award1(GrowId),
            NewAccItem = item_lib:merge(AwardList, AccItem),
            NGrowListT = lists:keyreplace(GrowId, #grow_data.goal_id, NGrowList, G#grow_data{status = 2}),
            {NewAccItem, NumT+1, NGrowListT};
        (_, DataT) ->
            DataT
        end,
    {GrowItem, NewNum, NewGrowList} = lists:foldl(GrowFun, {[], Num, GrowList}, GrowList),
    FinishFun = fun({FId, Goal, AwardList}, {AccItem, NFinList}) when NewNum >= Goal ->
            case lists:member(FId, NFinList) of
                false ->
                    NewAccItem = item_lib:merge(AwardList, AccItem),
                    {NewAccItem, [FId | NFinList]};
                _ ->
                    {AccItem, NFinList}
            end;
        (_, DateT) -> DateT
    end,
    {FinItem, NewFinList} = lists:foldl(FinishFun, {[], FinishList}, day_goals_data:get_finish_list(Period)),
    MailItem = WelfareItem ++ GrowItem ++ FinItem,
    NRole =
    case MailItem of
        [_ | _] when NewDay > 1 ->
            ?ERR("[~ts]id:~w 七日目标未领取奖励第二期已开启大于1天不发放:~w", [Role#role.name, Role#role.id, MailItem]),
            Role;
        [_ | _] ->
            {Assets, Items} = format:split_assets_items(MailItem),
            {ok, RoleT} = mail:add(Role, {?T("七日目标"), ?T("亲爱的冒险者大人, 七日目标活动中您有奖励未领取, 现为你奉上！"), Assets, Items, ?T("七日目标"), ?day_s + date:unixtime()}),
            RoleT;
        _ ->
            Role
    end,
    NewOldData = [{Period, NewNum, NewGrowList, NewWelfareList, NewFinList, L, MailItem} | OldData],
    {NRole#role{m_day_goals = #m_day_goals{period = Period + 1}}, NewOldData}.

%% @doc 登录时加载任务
-spec del_quest([#grow_data{}], #role{}) -> {[#grow_data{}], #role{}}.
del_quest([], Role) -> Role;
del_quest([#grow_data{progress = Progress}|Other], Role) ->
    Tids = [Tid || #quest_progress{finish = ?false, trigger = Tid} <- Progress, is_tuple(Tid)],
    NewRole = role_trigger:del(Tids, Role),
    del_quest(Other, NewRole).

%%del_quest(GrowData, Role) ->
%%    Fun = fun(#grow_data{progress = Progress}, Acc) ->
%%        Tids = [Tid || #quest_progress{finish = ?false, trigger = Tid} <- Progress, is_tuple(Tid)],
%%        role_trigger:del(Tids, Acc)
%%          end,
%%    lists:foldl(Fun, Role, GrowData).

%% @doc 登录时加载任务
-spec load_quest([#grow_data{}], [#grow_data{}], Label :: quest | feat | atom(), #role{}) -> {[#grow_data{}], #role{}}.
load_quest([], Quests, _Label, Role) ->
    {Quests, Role};
%% 已完成的任务不需要再加载进度
load_quest([Q = #grow_data{status = ?false, goal_id = GrowId, progress = Progress} | T], Quests, Label, Role) -> % 重载职业任务进度
    {NewProgress, NewRole} = load_progress(Progress, Label, GrowId, [], Role),
    case [Tmp || Tmp = #quest_progress{finish = ?false} <- NewProgress] of
        [] ->
            load_quest(T, [Q#grow_data{progress = NewProgress} | Quests], Label, NewRole);
        _ ->
            load_quest(T, [Q#grow_data{progress = NewProgress, status = ?false} | Quests], Label, NewRole)
    end;
load_quest([Q = #grow_data{goal_id = Qid, progress = Progress} | T], Quests, Label, Role) ->
    {NewProgress, NewRole} = load_progress(Progress, Label, Qid, [], Role),
    load_quest(T, [Q#grow_data{progress = NewProgress} | Quests], Label, NewRole).

%% @doc 加载任务进度
-spec load_progress(Progress, TypeLabel, QuestData, NewProgress, NewRole) -> {NewProgress, NewRole} when
    Progress :: [#quest_progress{}],
    NewProgress :: [#quest_progress{}],
    TypeLabel:: quest | atom(),
    QuestData :: pos_integer() | #quest_data{},
    NewProgress :: #role{}.
load_progress([], _TypeLabel, _Qid, [], Role) ->
    {[], Role};
load_progress([], _TypeLabel, _Qid, Progress, Role) ->
    {lists:reverse(Progress), Role};
load_progress([P = #quest_progress{finish = ?false, id = Id, label = Label, target = Target, param = Param} | T], TypeLabel, Qid, Progress, Role) -> % 主支任务
    {Tid, NewRole} = role_trigger:add(#trigger{label = Label, m = quest_progress, f = event, a = [TypeLabel, Qid, Id, Target, Param]}, Role),
    load_progress(T, TypeLabel, Qid, [P#quest_progress{trigger = Tid} | Progress], NewRole);
load_progress([P | T], TypeLabel, Qid, Progress, Role) -> %% 已完成进度 不用注册监听事件
    NewRole = quest_progress:monitor_quest_prog(TypeLabel, P, Qid, Role),
    load_progress(T, TypeLabel, Qid, [P#quest_progress{trigger = undefined} | Progress], NewRole).

do_ref([], L, _VipExp) ->
    L;
do_ref([{Day, Id, _Status, TargetVal, Val}|List], L, VipExp) ->
    case day_goals_data:get_welfare_condition(Id) of
        [{login,Day}|_] ->
            do_ref(List, lists:keystore(Id, 2, L, {Day, Id, 1, TargetVal, 1}), VipExp);
        [{charge_total,Num}] ->
            case VipExp<Num of
                true ->
                    do_ref(List, lists:keystore(Id, 2, L, {Day, Id, 0, TargetVal, Val + VipExp}), VipExp);
                _ ->
                    do_ref(List, lists:keystore(Id, 2, L, {Day, Id, 1, TargetVal, TargetVal}), VipExp)
            end;
        _ ->
            do_ref(List, L, VipExp)
    end.

do_revise_welfare(true, WelfareList, #role{reg_time = RegTime, m_day_goals = #m_day_goals{charge = AddCharge}}) ->
    Date = date:unixtime(),
    DayT = date:day_diff(RegTime, Date),
    Day = min(2, DayT rem 7 + 1),
    AllRmb = util:ceil(AddCharge * 0.1),
    Fun = fun({DayTemp, Id, Status, TargetVal, Value}, Acc) ->
        case day_goals_data:get_welfare_condition(Id) of
            _ when Status =/= 0 ->
                [{DayTemp, Id, Status, TargetVal, Value}|Acc];
            [{login, _}|_] when DayTemp =< Day ->
                [{DayTemp, Id, 1, TargetVal, 1}|Acc];
            [{charge_rmb, NeedRmb}|_] when AllRmb >= NeedRmb ->
                [{DayTemp, Id, 1, NeedRmb, NeedRmb}|Acc];
            [{charge_rmb, NeedRmb}|_] ->
                [{DayTemp, Id, 0, NeedRmb, AllRmb}|Acc];
            _ ->
                [{DayTemp, Id, Status, TargetVal, Value}|Acc]
        end
    end,
    lists:foldl(Fun, [], WelfareList);
do_revise_welfare(_, WelfareList, _) ->
    WelfareList.

do_ref2(Role = #role{lev = Lev, reg_time = RegTime,assets = #assets{vip_exp = VipExp},
    m_day_goals = MDayGoals = #m_day_goals{welfare_list = WelfareList, charge = AllCharge}}, Type, Gold, _PackageId) ->
%%    Date = date:unixtime(),
%%    Day = date:day_diff(RegTime, Date) + 1,
    {Period, Day} = get_period(RegTime),

    NewAllCharge = case Type of
        charge ->
            AllCharge + Gold;
        _ ->
            AllCharge
    end,
    AllRmb = util:uround(NewAllCharge * 0.1),
    AccRmb = charge_misc:charge_sum(Role),
    Fun = fun({DayT, IdT, Status, _, _}, {Acc, RoleTemp}) ->
                case Status == 0 of
                     true ->
                         case day_goals_data:get_welfare_condition(IdT) of
                             [{charge_total,Num}|_] when  Type == charge ->
                                 case VipExp>=Num andalso Period == ?day_goals_period_1 of
                                     true ->
                                         {lists:keystore(IdT, 2, Acc, {DayT, IdT, 1, Num, Num}), RoleTemp};
                                     _ when NewAllCharge >= Num ->
                                         {lists:keystore(IdT, 2, Acc, {DayT, IdT, 1, Num, Num}), RoleTemp};
                                     _ when Period == ?day_goals_period_1->
                                         {lists:keystore(IdT, 2, Acc, {DayT, IdT, 0, Num, VipExp}), RoleTemp};
                                     _ ->
                                         {lists:keystore(IdT, 2, Acc, {DayT, IdT, 1, Num, NewAllCharge}), RoleTemp}
                                 end;
                             [{evt_levup, LimitLv}] when Type == evt_levup ->
                                 case Lev >= LimitLv of
                                     true ->
                                         {lists:keystore(IdT, 2, Acc, {DayT, IdT, 1, LimitLv, LimitLv}),  RoleTemp};
                                     _ ->
                                         {lists:keystore(IdT, 2, Acc, {DayT, IdT, 1, LimitLv, Lev}),  RoleTemp}
                                 end;
                             [{day_charge, Num}|_] when Day == DayT andalso Type == charge ->
                                 OldNum = var:get_var(Role, day, ?var_day_day_goals_day_charge, 0),
                                 NewNum = OldNum + Gold,
                                 RoleTemp2 = var:set_var(RoleTemp, day, ?var_day_day_goals_day_charge, NewNum),
                                 case NewNum>=Num of
                                     true ->
                                         {lists:keystore(IdT, 2, Acc, {DayT, IdT, 1, Num, Num}), RoleTemp2};
                                     _ ->
                                         {lists:keystore(IdT, 2, Acc, {DayT, IdT, 0, Num, NewNum}), RoleTemp2}
                                 end;
                             [{charge_rmb, NeedRmb}|_] when Type == charge ->
                                 case AccRmb >= NeedRmb andalso Period == ?day_goals_period_1 of
                                     true ->
                                         {lists:keystore(IdT, 2, Acc, {DayT, IdT, 1, NeedRmb, NeedRmb}), RoleTemp};
                                     _ when AllRmb >= NeedRmb ->
                                         {lists:keystore(IdT, 2, Acc, {DayT, IdT, 1, NeedRmb, NeedRmb}), RoleTemp};
                                     _ when Period == ?day_goals_period_1->
                                         {lists:keystore(IdT, 2, Acc, {DayT, IdT, 0, NeedRmb, AccRmb}), RoleTemp};
                                     _ ->
                                         {lists:keystore(IdT, 2, Acc, {DayT, IdT, 0, NeedRmb, AllRmb}), RoleTemp}
                                 end;
                             _ ->
                                 {Acc, RoleTemp}
                         end;
                     _ -> {Acc, RoleTemp}
                 end;
            (_, {Acc, RoleTemp}) -> {Acc, RoleTemp}
    end,
    {NewWelfareList, Role2} = lists:foldl(Fun, {WelfareList, Role}, WelfareList),
    NewRole = Role2#role{m_day_goals = MDayGoals#m_day_goals{welfare_list = NewWelfareList, charge = NewAllCharge}},
    push_quest(NewRole),
    NewRole.

%% @doc 请求7日目标
info(Role = #role{reg_time = RegTime, m_day_goals = #m_day_goals{end_time = EndTime, num = Num, welfare_list = List1,
    grow_list = List2, price_list = List3, finish_list = List4, period = Period}})->
    Date = date:unixtime(),
    case Date > EndTime of
        true -> {false, ?T("活动已结束")};
        _ ->
            case get_period(RegTime) of
                {Period, Day}  ->
                    DayCharge = var:get_var(Role, day, ?var_day_day_goals_day_charge, 0),
                    FinishL = day_goals_data:get_finish_list(Period),
                    Fun = fun({FId, FNum, _}, Acc) ->
                        case lists:member(FId, List4) of
                            true ->
                                [{FId, 2}|Acc];
                            _ ->
                                Status = util:if_true(Num >= FNum, ?true, ?false),
                                [{FId, Status}|Acc]
                        end
                          end,
                    NList4 = lists:foldl(Fun, [], FinishL),
                    {ok, Period, DayCharge, Day, Num, EndTime - Date, List1, List2, List3, NList4};
                _ ->
                    {false, ?T("数据异常")}
            end
    end.

%% @doc 任务请求7日目标，非当天及之前的任务修改状态，避免红点
info_quest(Role = #role{reg_time = RegTime, m_day_goals = #m_day_goals{end_time = EndTime, num = Num, welfare_list = List1,
    grow_list = List2, price_list = List3, finish_list = List4}})->
    Date = date:unixtime(),
    case Date > EndTime of
        true -> {false, ?T("活动已结束")};
        _ ->
            {Period, Day} = get_period(RegTime),
            DayCharge = var:get_var(Role, day, ?var_day_day_goals_day_charge, 0),
            FinishL = day_goals_data:get_finish_list(Period),
            Fun = fun({FId, FNum, _}, Acc) ->
                case lists:member(FId, List4) of
                    true ->
                        [{FId, 2}|Acc];
                    _ ->
                        Status = util:if_true(Num >= FNum, ?true, ?false),
                        [{FId, Status}|Acc]
                end
                  end,
            NList4 = lists:foldl(Fun, [], FinishL),
            Fun2 = fun(GrowData = #grow_data{day = GDay, status = ?true}, Acc) when GDay > Day ->
                        [GrowData#grow_data{status = ?false}|Acc];
                    (GrowData, Acc) -> [GrowData|Acc]
                   end,
            NList2 = lists:foldl(Fun2, [], List2),
            NList3 = [{BuyId, 1}|| {BuyId, _} <- List3],
            {ok, Period, DayCharge, Day, Num, EndTime - Date, List1, NList2, NList3, NList4}
    end.

%% @doc 推送七日目标数据
push(Role) ->
    Data = case day_goals:info(Role) of
        {false, Msg} ->
            {?false, Msg, 0, 0, 0,0,0,[],[],[],[]};
        {ok, Period, Charge, Day, Num, EndTime, WelfareList, GrowList, PriceList, FinishList} ->
            PushPeriod = min(Period, ?day_goals_period_7),
            {?true, <<>>, PushPeriod, Charge, Day, Num, EndTime, WelfareList, GrowList, PriceList, FinishList}
    end,
    sys_conn:pack_send(13601, Data),
    ok.

%% @doc 更新七日目标任务进度
push_quest(Role) ->
    Data = case info_quest(Role) of
               {false, Msg} ->
                   {?false, Msg, 0, 0, 0,0,0,[],[],[],[]};
               {ok, Period, Charge, Day, Num, EndTime, WelfareList, GrowList, PriceList, FinishList} ->
                   PushPeriod = min(Period, ?day_goals_period_7),
                   {?true, <<>>, PushPeriod, Charge, Day, Num, EndTime, WelfareList, GrowList, PriceList, FinishList}
           end,
    sys_conn:pack_send(13601, Data),
    ok.

%% @doc 领取奖励
get_award(Role = #role{reg_time = RegTime, m_day_goals = #m_day_goals{end_time = EndTime, num = Num, welfare_list = List1}}, ?day_goals_award_welfare, Id) ->
    Date = date:unixtime(),
    case Date > EndTime of
        true -> {false, ?T("活动已结束")};
        _ ->
            case lists:keyfind(Id, 2, List1) of
                {_, Id, 1, TargetVal, Val} ->
                    {_Period, MyDay} = get_period(RegTime),
                    {ThisDay, AwardList} = day_goals_data:get_award1(Id),
                    case ThisDay > MyDay of
                        true -> {false, ?T("请明天再来领取")};
                        _ ->
                            GL = format:val_to_gain(AwardList, day_goals),
                            case role_gain:do_notice(Role, GL) of
                                {false, #gain{msg = Msg}} ->
                                    {false, Msg};
                                {ok, Role3 = #role{m_day_goals = MDayGoals}} ->
                                    log:log_gain(GL, Role, Role3, ?log_days_goals, util:fbin("七日目标奖励领取:~w", [Id])),
                                    NewList1 = lists:keyreplace(Id, 2, List1, {ThisDay, Id, 2, TargetVal, Val}),
                                    NewNum = Num+1,
                                    NRole = Role3#role{m_day_goals = MDayGoals#m_day_goals{num = NewNum, welfare_list = NewList1}},
                                    log:save(join, {NRole, ?LS("七日目标"), util:fbin(?LS("Day_~w"), [Id])}),
                                    {ok, 2, NewNum, NRole}
                            end
                    end;
                {_, Id, 2, _, _} ->
                    {false, ?T("奖励已领取")};
                _ ->
                    {false, ?T("条件未达成，不可领取")}
            end
    end;
get_award(Role = #role{lev = Lev, reg_time = RegTime, m_day_goals = #m_day_goals{end_time = EndTime, num = Num, grow_list = List2}}, Type, Id)
    when Type =:= ?day_goals_award_grow1 orelse Type =:= ?day_goals_award_grow2 ->
    Date = date:unixtime(),
    case Date > EndTime of
        true -> {false, ?T("活动已结束")};
        _ ->
            case lists:keyfind(Id, #grow_data.goal_id, List2) of
                GrowData = #grow_data{goal_id = Id, status = 1} ->
                    {Period, MyDay} = get_period(RegTime),
                    ListsTemp = day_goals_data:get_grow_list(Period),
                    case lists:keyfind(Id, 2, ListsTemp) of
                        {_, _, LimitLev} ->
                            case LimitLev > Lev of
                                true ->
                                    {false, ?T("等级不足")};
                                _ ->
                                    {ThisDay, AwardList} = day_goals_data:get_award1(Id),
                                    case ThisDay > MyDay of
                                        true -> {false, ?T("请明天再来领取")};
                                        _ ->
                                            GL = format:val_to_gain(AwardList, day_goals),
                                            case role_gain:do_notice(Role, GL) of
                                                {false, #gain{msg = Msg}} ->
                                                    {false, Msg};
                                                {ok, Role2 = #role{m_day_goals = MDayGoals}} ->
                                                    log:log_gain(GL, Role, Role2, ?log_days_goals, util:fbin("七日目标奖励领取:~w", [Id])),
                                                    NewList2 = lists:keyreplace(Id, #grow_data.goal_id, List2, GrowData#grow_data{status = 2}),
                                                    NewNum = Num+1,
                                                    NRole = Role2#role{m_day_goals = MDayGoals#m_day_goals{num = NewNum, grow_list = NewList2}},
                                                    log:save(join, {NRole, ?LS("七日目标"), util:fbin(?LS("Task_~w"), [Id])}),
                                                    {ok, 2, NewNum, NRole}
                                            end
                                    end
                            end;
                        _ ->
                            {false, ?T("参数错误")}
                    end;
                #grow_data{status = 2} ->
                    {false, ?T("奖励已领取")};
                _ ->
                    {false, ?T("条件未达成，不可领取")}
            end
    end;
get_award(Role = #role{m_vip = #m_vip{lev = VipLev}, reg_time = RegTime, m_day_goals = #m_day_goals{end_time = EndTime, num = Num, price_list = List3}}, ?day_goals_award_price, Id) ->
    Date = date:unixtime(),
    case Date > EndTime of
        true -> {false, ?T("活动已结束")};
        _ ->
            case lists:keyfind(Id, 1, List3) of
                {Id, 0} ->
                    {_Period, MyDay} = get_period(RegTime),
                    {Day, VipLimit, Price, AwardList} = day_goals_data:get_award2(Id),
                    if
                        Day > MyDay -> {false, ?T("请明天再来购买")};
                        VipLimit > VipLev -> {false, util:fbin(?T("需要VIP~w级才能购买"), [VipLimit])};
                        true ->
                            Loss = [#loss{label = gold, val = Price}],
                            Gain = format:val_to_gain(AwardList, day_goals_buy),
                            GL = Loss ++ Gain,
                            case role_gain:do_notice(Role, GL) of
                                {false, #gain{msg = Msg}} ->
                                    {false, Msg};
                                {false, #loss{msg = Msg}} ->
                                    {false, Msg};
                                {ok, Role1 = #role{m_day_goals = MDayGoals}} ->
                                    log:log_gain(GL, Role, Role1, ?log_days_goals, util:fbin("七日目标半价购买:~w", [Id])),
                                    NewList3 = lists:keyreplace(Id, 1, List3, {Id, 1}),
                                    NewNum = Num+1,
                                    NRole = Role1#role{m_day_goals = MDayGoals#m_day_goals{num = NewNum, price_list = NewList3}},
                                    log:save(join, {NRole, ?LS("七日目标"), util:fbin(?LS("Buy_~w"), [Id])}),
                                    {ok, 1, NewNum, NRole}
                            end
                    end;
                _ ->
                    {false, ?T("已购买")}
            end
    end;
get_award(Role = #role{reg_time = RegTime, m_day_goals = #m_day_goals{end_time = EndTime, num = Num, finish_list = List4}}, ?day_goals_award_finish, Id) ->
    Date = date:unixtime(),
    case Date > EndTime of
        true -> {false, ?T("活动已结束")};
        _ ->
%%            MyDay = date:day_diff(RegTime, Date) + 1,
            {Period, MyDay} = get_period(RegTime),
            Flag4 = lists:member(Id, List4),
            {GoalNum, AwardList} = day_goals_data:get_award3(Id),
            AllIds = day_goals_data:get_finish_list(Period),
            case lists:keymember(Id, 1, AllIds) of
                false ->
                    {false, ?T("参数错误")};
                _ ->
                    case MyDay > 7 of
                        true ->
                            {false, ?T("超出奖励领取时间")};
                        _ ->
                            case Flag4 of
                                true ->
                                    {false, ?T("奖励已领取")};
                                _ ->
                                    case Num >= GoalNum of
                                        false ->
                                            {false, ?T("未到可领取条件")};
                                        _ ->
                                            GL = format:val_to_gain(AwardList, day_goals),
                                            case role_gain:do_notice(Role, GL) of
                                                {false, #gain{msg = Msg}} ->
                                                    {false, Msg};
                                                {ok, Role2 = #role{m_day_goals = MDayGoals}} ->
                                                    log:log_gain(GL, Role, Role2, ?log_days_goals, util:fbin("七日目标奖励领取:~w", [Id])),
                                                    NewList4 = [Id | List4],
                                                    NewNum = Num+1,
                                                    NRole = Role2#role{m_day_goals = MDayGoals#m_day_goals{num = NewNum, finish_list = NewList4}},
                                                    log:save(join, {NRole, ?LS("七日目标"), util:fbin(?LS("Finish_~w"), [Id])}),
                                                    {ok, 2, NewNum, NRole}
                                            end
                                    end
                            end
                    end
            end
    end;
get_award(_, _, _) ->
    {false, ?T("领取参数错误")}.

reset_progress_val(#role{reg_time = RegTime, m_day_goals = #m_day_goals{period = 7}}, [Prog = #quest_progress{label = evt_arena_fight}], _GrowId) ->
    Day = date:day_diff(RegTime, date:unixtime()),
    PeriodDay = min(2, Day rem 7 + 1),
    NewNum = PeriodDay * 5,
    [update_prog(Prog, NewNum)];

reset_progress_val(#role{reg_time = RegTime, m_day_goals = #m_day_goals{period = 7}}, [Prog = #quest_progress{label = evt_guild_dun_fight}], _GrowId) ->
    Day = date:day_diff(RegTime, date:unixtime()),
    PeriodDay = min(2, Day rem 7 + 1),
    NewNum = PeriodDay * 5,
    [update_prog(Prog, NewNum)];

reset_progress_val(#role{reg_time = RegTime, m_day_goals = #m_day_goals{period = 7}}, [Prog = #quest_progress{label = evt_dungeon_stone_fight}], _GrowId) ->
    Day = date:day_diff(RegTime, date:unixtime()),
    PeriodDay = min(2, Day rem 7 + 1),
    NewNum = PeriodDay * 8,
    [update_prog(Prog, NewNum)];

reset_progress_val(#role{reg_time = RegTime, m_day_goals = #m_day_goals{period = 7}}, [Prog = #quest_progress{label = evt_star_tower_pass}], _GrowId) ->
    Day = date:day_diff(RegTime, date:unixtime()),
    PeriodDay = min(2, Day rem 7 + 1),
    NewNum = PeriodDay * 4,
    [update_prog(Prog, NewNum)];

reset_progress_val(#role{reg_time = RegTime, m_day_goals = #m_day_goals{period = 7}}, [Prog = #quest_progress{label = evt_expedition_fight_count}], _GrowId) ->
    Day = date:day_diff(RegTime, date:unixtime()),
    PeriodDay = min(2, Day rem 7 + 1),
    NewNum = PeriodDay * 8,
    [update_prog(Prog, NewNum)];

reset_progress_val(#role{reg_time = RegTime, m_day_goals = #m_day_goals{period = 7}}, [Prog = #quest_progress{label = evt_artifact_recast}], _GrowId) ->
    Day = date:day_diff(RegTime, date:unixtime()),
    PeriodDay = min(2, Day rem 7 + 1),
    NewNum = PeriodDay * 1,
    [update_prog(Prog, NewNum)];

reset_progress_val(#role{reg_time = RegTime, m_day_goals = #m_day_goals{period = 7}}, [Prog = #quest_progress{label = evt_adventure_treasure_open}], _GrowId) ->
    Day = date:day_diff(RegTime, date:unixtime()),
    PeriodDay = min(2, Day rem 7 + 1),
    NewNum = PeriodDay * 4,
    [update_prog(Prog, NewNum)];

reset_progress_val(#role{reg_time = RegTime, m_day_goals = #m_day_goals{period = 7}}, [Prog = #quest_progress{label = evt_shipping, param = []}], _GrowId) ->
    Day = date:day_diff(RegTime, date:unixtime()),
    PeriodDay = min(2, Day rem 7 + 1),
    NewNum = PeriodDay * 8,
    [update_prog(Prog, NewNum)];

reset_progress_val(#role{reg_time = RegTime, m_day_goals = #m_day_goals{period = 7}}, [Prog = #quest_progress{label = evt_shipping_refresh}], _GrowId) ->
    Day = date:day_diff(RegTime, date:unixtime()),
    PeriodDay = min(2, Day rem 7 + 1),
    NewNum = PeriodDay * 5,
    [update_prog(Prog, NewNum)];

reset_progress_val(#role{reg_time = RegTime, m_day_goals = #m_day_goals{period = 7}}, [Prog = #quest_progress{label = evt_adventure_item_expend_count}], _GrowId) ->
    Day = date:day_diff(RegTime, date:unixtime()),
    PeriodDay = min(2, Day rem 7 + 1),
    NewNum = PeriodDay * 3,
    [update_prog(Prog, NewNum)];

reset_progress_val(Role, Progress, GrowId) ->
    quest_prog_init:do(Role, Progress, GrowId).

%% 重算进度
update_prog(Prog, Val) ->
    #quest_progress{target_val = TarVal, value = OldVal} = Prog,
    if
        Val >= TarVal -> Prog#quest_progress{finish = ?true, value = TarVal};
        Val > OldVal -> Prog#quest_progress{value = Val};
        true -> Prog
    end.