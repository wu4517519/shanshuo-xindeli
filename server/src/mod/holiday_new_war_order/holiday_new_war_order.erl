%%----------------------------------------------------
%% 新版战令（个人时间）
%%
%%
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------
-module(holiday_new_war_order).
-export([
    init/0
    ,apply_timer/1
    ,init_war_order/1
    ,zero_flush/1
    ,reissue/1
    ,login/1
    ,fire/2
    ,push_quest/1
    ,push_lev_reward/1
    ,push_change_lev/2
    ,push_gift/1
    ,update_quest/3
    ,commit_quest/2
    ,take_lev_reward/2
    ,is_charge_new_war_order/2
]).
-export([
    gm_set_day/2
]).
-include("common.hrl").
-include("role.hrl").
-include("new_war_order.hrl").
-include("quest.hrl").
-include("gain.hrl").
-include("log.hrl").
-include("activity.hrl").
-include("assets.hrl").
-include("timer.hrl").
-include("var.hrl").

%% 2020/3/4补发称号
reissue(all) ->
    role_group:apply(world, {holiday_new_war_order, reissue, []});
reissue(Role = #role{id = RoleId, name = Name, m_new_war_order = #m_new_war_order{period = OldPeriod, period_day = Day, rmb_status = OldRmbStatus}}) ->
    case var:get_var(Role, other, ?var_other_new_war_order_reissue, ?false) of
        ?false ->
            case OldRmbStatus of
                ?true when OldPeriod =/= 0 ->
                    NRole = var:set_var(Role, other, ?var_other_new_war_order_reissue, ?true),
                    Reward = [{50904,1},{80265,2000}],
                    {Assets, Items} = format:split_assets_items(Reward),
                    {ok, NRole1} = mail:add(NRole, {util:fbin("英灵战令称号补发", []), util:fbin("亲爱的冒险者大人，以下是英灵战令称号补发内容，请查收", []), Assets, Items, ?LS("英灵战令称号补发"), ?day_s + date:unixtime()}),
                    ?INFO("玩家~w，Name:~ts执行了新战令称号补发", [RoleId, Name]),
                    {ok, NRole1};
                _ ->
                    ?DEBUG("玩家~w，Name:~ts执行了新战令称号补发时的期数：~w, 天数：~w, 充值状态：~w", [RoleId, Name, OldPeriod, Day, OldRmbStatus]),
                    NRole1 = var:set_var(Role, other, ?var_other_new_war_order_reissue, 2),
                    {ok, NRole1}
            end;
        _ ->
            {ok, Role}
    end.

%% 设置战令当前天数
-spec gm_set_day(#role{}, pos_integer()) -> {ok, #role{}}.
gm_set_day(Role = #role{m_new_war_order = MWarOrder = #m_new_war_order{period = OldPeriod, quest_list = QuestList}}, Day) ->
    PeriodDay = holiday_new_war_order_data:get_period_day(OldPeriod),
    NewStartTime = date:unixtime({zero, date:unixtime() - ?day_s(min(PeriodDay, Day) - 1)}),
    NewEndTime = NewStartTime + ?day_s(PeriodDay) - 1,
    NewQuestList = do_gm_reload(QuestList, NewStartTime, NewEndTime, []),
    NRole = Role#role{m_new_war_order = MWarOrder#m_new_war_order{start_time = NewStartTime, quest_list = NewQuestList}},
    zero_flush(NRole).
do_gm_reload([], _, _, QuestList) ->
    QuestList;
do_gm_reload([Quest = #quest{id = Id} | T], StartTime, EndTime, QuestList) ->
    case holiday_new_war_order_data:get_quest(Id) of
        #new_war_order_data{quest_type = QuestType, day = Day, max_day = WeekMaxDay} ->
            NewEndTimeT = if
                              QuestType == ?quest_new_war_order_daily-> StartTime + ?day_s(Day) - 1;
                              QuestType == ?quest_new_war_order_week -> StartTime + ?day_s(WeekMaxDay) - 1;
                              true -> EndTime
                          end,
            NewEndTime = min(NewEndTimeT, EndTime),
            NewQuest = Quest#quest{end_time = NewEndTime},
            do_gm_reload(T, StartTime, EndTime, [NewQuest | QuestList]);
        _ ->
            do_gm_reload(T, StartTime, EndTime, QuestList)
    end.


%% 初始化
-spec init() -> #m_new_war_order{}.
init() -> #m_new_war_order{}.

%% @doc 初始化战令
init_war_order(Role = #role{lev = Lev, m_new_war_order = WarOrder = #m_new_war_order{period = Period}}) ->
    OpenCond = holiday_new_war_order_data:open_cond(1),
    Now = date:unixtime(),
    NewRole =
    case role_misc:check_open_cond(OpenCond, Role) of
        true when Period =:= 0 ->
            PeriodDay = holiday_new_war_order_data:get_period_day(1),
            StartTime = date:unixtime({zero, Now}),
            EndTime = StartTime + ?day_s(PeriodDay) - 1,
            NRole = Role#role{m_new_war_order = WarOrder#m_new_war_order{start_time = StartTime, period = 1, period_day = 1, period_lev = Lev, day_lev = Lev, week_lev = Lev, end_time = EndTime, rmb_status = 0,quest_list = [], card = [], lev_reward = []}},
            NRole1 = check_new_quest(NRole, StartTime),
            set_activity_status(1, ?activity_status_start, []),
            push_gift(NRole1),
            push_quest(NRole1),
            Timer1 = #timer{id = new_war_order_point, timeout = 2 * 1000, times = 1, m = ?MODULE, f = apply_timer, a = []},
            NRole2 = role_timer:set(Timer1, NRole1),
            NRole2;
        _ ->
            Role
    end,
    NewRole.

%% 初始化、换期后过两秒才推送红点
apply_timer(Role) ->
    sys_conn:pack_send(28708, {?true}),
    {ok, Role}.

%% @doc 0点更新
-spec zero_flush(#role{}) -> {ok, #role{}}.
zero_flush(Role = #role{m_new_war_order = #m_new_war_order{period = 0}}) ->
    NewRole = init_war_order(Role),
    {ok, NewRole};
zero_flush(Role = #role{lev = Lev, m_new_war_order = #m_new_war_order{period = OldPeriod, week_lev = OldWeekLev, start_time = StartTime}}) ->
    MaxPeriodDay = holiday_new_war_order_data:get_period_day(OldPeriod),
    MaxPeriod = holiday_new_war_order_data:max_period(),
    Now = date:unixtime(),
    NewPeriodDay = date:day_diff(StartTime, Now) + 1,
    NewRole1 = case NewPeriodDay > MaxPeriodDay of
                  false ->
                      {Role1, DelQuestList} = reissue_award(Role, 0),
                      NRole = #role{m_new_war_order = MWarOrder} = del_quest(DelQuestList, Role1),
                      WeekDayList = lists:usort(holiday_new_war_order_data:week_start_day(OldPeriod)),
                      NewWeekLev =
                      case lists:member(NewPeriodDay, WeekDayList) of
                          true ->
                              Lev;
                          _ ->
                              OldWeekLev
                      end,
                      NRole1 =NRole#role{m_new_war_order = MWarOrder#m_new_war_order{period_day = NewPeriodDay, day_lev = Lev, week_lev = NewWeekLev}},
                      NewRole = check_new_quest(NRole1, StartTime),
                      set_activity_status(OldPeriod, ?activity_status_start, []),
                      push_gift(NewRole),
                      push_quest(NewRole),
                      NewRole;
                  _ ->  %% 新周期
                      {NNRole, DelQuestList}= reissue_award(Role, 1),
                      NRole = #role{m_new_war_order = NewWarOrder} = del_quest(DelQuestList, NNRole),
                      NewPeriodDay1 = NewPeriodDay rem MaxPeriodDay,
                      NewPeriodDay2 = util:if_true(NewPeriodDay1 =:= 0, MaxPeriodDay, NewPeriodDay1),
                      NewStartTime = date:unixtime(zero) - ?day_s(NewPeriodDay2 - 1),
                      CrossPeriod = util:if_true(NewPeriodDay1 =:= 0, trunc(NewPeriodDay/MaxPeriodDay) -1, trunc(NewPeriodDay/MaxPeriodDay)),
                      NewPeriod = min(OldPeriod + CrossPeriod, MaxPeriod),
                      NewMaxPeriodDay = holiday_new_war_order_data:get_period_day(NewPeriod),
                      NewEndTime = NewStartTime + ?day_s(NewMaxPeriodDay) - 1,
                      NRole1 = NRole#role{m_new_war_order = NewWarOrder#m_new_war_order{period = NewPeriod, start_time = NewStartTime, period_day = NewPeriodDay2, period_lev = Lev, day_lev = Lev, week_lev = Lev, end_time = NewEndTime, rmb_status = 0, quest_list = [], card = [], lev_reward = []}},
                      NewRole = check_new_quest(NRole1, NewStartTime),
                      set_activity_status(OldPeriod, ?activity_status_end, []),
                      set_activity_status(NewPeriod, ?activity_status_start, []),
                      push_gift(NewRole),
                      push_quest(NewRole),
                      Timer1 = #timer{id = new_war_order_point, timeout = 2 * 1000, times = 1, m = ?MODULE, f = apply_timer, a = []},
                      NRole2 = role_timer:set(Timer1, NewRole),
                      NRole2
              end,
    {ok, NewRole1}.

%% 登陆处理
-spec login(#role{}) -> {ok, #role{}}.
login(PRole = #role{lev = Lev, m_new_war_order = #m_new_war_order{period = OldPeriod, period_day = OldPeriodDay, week_lev = OldWeekLev, start_time = StartTime, quest_list = QuestList, rmb_status = OldRmbStatus}}) ->
    {ok, Role} = reissue(PRole),
    case OldPeriod =:= 0 of
        true ->
            NewRole = init_war_order(Role),
            {ok, NewRole};
        _ ->
            MaxPeriodDay = holiday_new_war_order_data:get_period_day(OldPeriod),
            MaxPeriod = holiday_new_war_order_data:max_period(),
            Now = date:unixtime(),
            NewPeriodDay = date:day_diff(StartTime, Now) + 1,
            NewRole1 = case NewPeriodDay > MaxPeriodDay of
                           true ->  %% 新周期
                               {NRole = #role{m_new_war_order = NewWarOrder}, _}= reissue_award(Role, 1),
                               NewPeriodDay1 = NewPeriodDay rem MaxPeriodDay,
                               NewPeriodDay2 = util:if_true(NewPeriodDay1 =:= 0, MaxPeriodDay, NewPeriodDay1),
                               NewStartTime = date:unixtime(zero) - ?day_s(NewPeriodDay2 - 1),
                               CrossPeriod = util:if_true(NewPeriodDay1 =:= 0, trunc(NewPeriodDay/MaxPeriodDay) -1, trunc(NewPeriodDay/MaxPeriodDay)),
                               NewPeriod = min(OldPeriod + CrossPeriod, MaxPeriod),
                               NewMaxPeriodDay = holiday_new_war_order_data:get_period_day(NewPeriod),
                               NewEndTime = NewStartTime + ?day_s(NewMaxPeriodDay) - 1,
                               NRole1 = NRole#role{m_new_war_order = NewWarOrder#m_new_war_order{period = NewPeriod, start_time = NewStartTime, period_day = NewPeriodDay2, period_lev = Lev, day_lev = Lev, week_lev = Lev, end_time = NewEndTime, rmb_status = 0, quest_list = [], card = [], lev_reward = []}},
                               NewRole = check_new_quest(NRole1, NewStartTime),
                               set_activity_status(OldPeriod, ?activity_status_end, []),
                               set_activity_status(NewPeriod, ?activity_status_start, []),
                               push_gift(NewRole),
                               push_quest(NewRole),
                               Timer1 = #timer{id = new_war_order_point, timeout = 2 * 1000, times = 1, m = ?MODULE, f = apply_timer, a = []},
                               NRole2 = role_timer:set(Timer1, NewRole),
                               NRole2;
                           false when NewPeriodDay =:= OldPeriodDay ->    %% 同一天
                               QuestList1 = quest_revise:do_list(Role, holiday_new_war_order, QuestList),
                               {NewQuestList, Role1 = #role{m_new_war_order = MWarOrder}} = quest:load_quest(QuestList1, [], holiday_new_war_order, Role),
                               NewRole = check_new_quest(Role1#role{m_new_war_order = MWarOrder#m_new_war_order{quest_list = NewQuestList}}, StartTime),
                               set_activity_status(OldPeriod, ?activity_status_start, []),
                               push_gift(NewRole),
                               push_quest(NewRole),
                               NewRole;
                           _ ->
                               {Role1 = #role{m_new_war_order = #m_new_war_order{quest_list = QuestList1}}, _} = reissue_award(Role, 0),
                               QuestList2 = quest_revise:do_list(Role1, holiday_new_war_order, QuestList1),
                               {NewQuestList, NRole = #role{m_new_war_order = MWarOrder}} = quest:load_quest(QuestList2, [], holiday_new_war_order, Role1),
                               WeekDayList = lists:usort(holiday_new_war_order_data:week_start_day(OldPeriod)),
                               NewWeekLev =
                                   case lists:member(NewPeriodDay, WeekDayList) of
                                       true ->
                                           Lev;
                                       _ ->
                                           OldWeekLev
                                   end,
                               NRole1 = NRole#role{m_new_war_order = MWarOrder#m_new_war_order{period_day = NewPeriodDay, quest_list = NewQuestList, day_lev = Lev, week_lev = NewWeekLev}},
                               NewRole = check_new_quest(NRole1, StartTime),
                               set_activity_status(OldPeriod, ?activity_status_start, []),
                               push_gift(NewRole),
                               push_quest(NewRole),
                               NewRole
                       end,
            {ok, NewRole1}
    end.

%% @doc 激活
-spec fire(#role{}, map()) -> {ok, #role{}}.
fire(Role = #role{name = Name, m_new_war_order = #m_new_war_order{period = Period, card = CardL}}, Opt = #{sn := Sn, package_id := PackageId, money := Money}) ->
    case holiday_new_war_order_data:charge({Period, PackageId}) of
        CardId when is_integer(CardId) ->
            case lists:keyfind(CardId, 1, CardL) of
                false ->
                    Reward =  holiday_new_war_order_data:get_card_award({Period, CardId}),
                    Gain = format:val_to_gain(Reward, holiday_new_war_order),
                    case role_gain:do_notice(Role, Gain) of
                        {false, _} ->
                            ?ERR("~w领取新版战令礼包~w失败", [Role#role.name, CardId]),
                            {ok, Role};
                        {ok, Role1 = #role{m_new_war_order = MWarOrder}} ->
                            NewCardL = lists:keystore(CardId, 1, CardL, {CardId, 1}),
                            NewRole = Role1#role{m_new_war_order = MWarOrder#m_new_war_order{card = NewCardL, rmb_status = ?true}},
                            log:log_gain(Gain, Role, NewRole, ?LS("运营活动_新版战令"), util:fbin("战令进阶卡:~w", [CardId])),
                            notice:broadcast(rumor_left_top, color:msg(?T("恭喜~ts玩家激活~ts进阶奖励，冒险大陆再添一位冒险勇士！"), [{role, Name}, holiday_new_war_order_data:period_name(Period)])),
                            push_gift(NewRole),
                            {ok, NewRole}
                    end;
                _ ->
                    {ok, NRole, _} = charge_lib:to_gold(Role, Opt),
                    log:log_assets(gold, Role, NRole, ?LS("运营活动_新版战令"), util:fbin("战令活动充值:money=~w,sn=~ts package_id=~w", [Money, Sn, PackageId])),
                    {ok, NRole}
            end;
        _ ->
            {ok, Role}
    end.

%% @doc 任务进度更新
-spec update_quest(#role{}, #quest{}, #quest_progress{}) -> #role{}.
update_quest(Role = #role{m_new_war_order = MWarOrder = #m_new_war_order{quest_list = QuestList}}, Q = #quest{id = QuestId, progress = P}, Progress = #quest_progress{id = ProgressId}) ->
    NewP = lists:keyreplace(ProgressId, #quest_progress.id, P, Progress),
    case [false || #quest_progress{finish = ?false} <- NewP] of
        [] -> %% 所有进度完成 本成就可提交
            NewQuest = Q#quest{progress = NewP, finish = ?true},
            NewQuestList = lists:keyreplace(QuestId, #quest.id, QuestList, NewQuest),
            NewRole = Role#role{m_new_war_order = MWarOrder#m_new_war_order{quest_list = NewQuestList}},
            push_quest(NewRole, [NewQuest]),
            NewRole;
        _ -> %% 有进度没完成 还不能提交
            NewQuest = Q#quest{progress = NewP},
            NewQuestList = lists:keyreplace(QuestId, #quest.id, QuestList, NewQuest),
            push_quest(Role, [NewQuest]),
            Role#role{m_new_war_order = MWarOrder#m_new_war_order{quest_list = NewQuestList}}
    end.

%% @doc 推送任务信息
-spec push_quest(#role{}) -> ok.
push_quest(Role = #role{m_new_war_order = #m_new_war_order{quest_list = QuestList, period = Period, period_lev = PeriodLev, day_lev = DayLev, week_lev = WeekLev, period_day = PeriodDay, end_time = EndTime, rmb_status = RmbStatus}}) ->
    CliList = [to_cli(I) || I = #quest{} <- QuestList],
    {Lev, Exp} = calc_lev(Role),
    sys_conn:pack_send(28700, {Period, PeriodDay, EndTime, Lev, Exp, PeriodLev, DayLev, WeekLev, RmbStatus, CliList}),
    ok.

%% @doc 推送任务信息
-spec push_quest(#role{}, list()) -> ok.
push_quest(_Role, List) ->
    CliList = [to_cli(I) || I <- List],
    sys_conn:pack_send(28701, {CliList}),
    ok.
to_cli(#quest{id = Id, finish = Finish, type = Type, end_time = EndTime, progress = [#quest_progress{target_val = TarVal, value = Val}]}) ->
    {Id, Type, Finish, TarVal, Val, EndTime};
to_cli(#quest{id = Id, type = Type, finish = Finish, progress = []}) ->
    {Id, Type, Finish, 1, 1, 0}.

%% @doc 推送等级变化
-spec push_change_lev(#role{}, pos_integer()) -> ok.
push_change_lev(Role = #role{m_new_war_order = #m_new_war_order{period = Period}}, ItemId) ->
    NeedItemId = holiday_new_war_order_data:get_exp_item(Period),
    case ItemId =:= NeedItemId of
        true ->
            {Lev, Exp} = calc_lev(Role),
            sys_conn:pack_send(28705, {Lev, Exp}),
            ok;
        _ ->
            ok
    end.

%% @doc 推送等级奖励
-spec push_lev_reward(#role{}) -> ok.
push_lev_reward(Role = #role{m_new_war_order = #m_new_war_order{lev_reward = LevReward}}) ->
    {Lev, _} = calc_lev(Role),
    sys_conn:pack_send(28703, {Lev, LevReward}),
    ok.

%% 推送进阶卡情况
-spec push_gift(#role{}) -> ok.
push_gift(#role{m_new_war_order = #m_new_war_order{rmb_status = RmbStatus, card = CardL}}) ->
    sys_conn:pack_send(28706, {RmbStatus, CardL}),
    ok.

%% @doc 领取等级奖励
-spec take_lev_reward(#role{}, pos_integer()) -> {ok, #role{}} | {false, bitstring()}.
take_lev_reward(Role = #role{m_new_war_order = #m_new_war_order{lev_reward = LevReward, period = Period, rmb_status = RmbStatus, period_lev = PLev}}, 0) ->  %% 一键领取
    {Lev, _} = calc_lev(Role),
    case holiday_new_war_order_data:lev_reward_list(Period) of
        LevRewardCfg = [_ | _] ->
            CanGetLevReward = [LevCfg || LevCfg <- LevRewardCfg, Lev >= LevCfg],
            Fun = fun(LevT, {AllRewardT, LevRewardT}) ->
                        RewardT = holiday_new_war_order_data:get_lev_reward({Period, LevT, PLev}),
                        RmbRewardT = holiday_new_war_order_data:get_rmb_lev_reward({Period, LevT, PLev}),
                        case lists:keyfind(LevT, 1, LevRewardT) of
                            false ->  %% 本等级级都没有领取过
                                case RmbStatus == ?true of
                                    true -> %% 可领取付费奖励
                                        Reward1 = item_lib:merge(RewardT, RmbRewardT),
                                        NAllRewardT = item_lib:merge(Reward1, AllRewardT),
                                        NLevRewardT = lists:keystore(LevT, 1, LevRewardT, {LevT, ?true, ?true}),
                                        {NAllRewardT, NLevRewardT};
                                    _ ->
                                        case RewardT of
                                            [_ | _] ->
                                                NAllRewardT = item_lib:merge(RewardT, AllRewardT),
                                                NLevRewardT = lists:keystore(LevT, 1, LevRewardT, {LevT, ?true, ?false}),
                                                {NAllRewardT, NLevRewardT};
                                            _ -> %% 因为没有普通奖励，就不处理
                                                {AllRewardT, LevRewardT}
                                        end
                                end;
                            {_, ?true, ?false} when RmbStatus == ?true ->  %% 付费奖励未领取
                                NAllRewardT = item_lib:merge(RmbRewardT, AllRewardT),
                                NLevRewardT = lists:keystore(LevT, 1, LevRewardT, {LevT, ?true, ?true}),
                                {NAllRewardT, NLevRewardT};
                            _ ->  %% 其他情况没有可领取的奖励
                                {AllRewardT, LevRewardT}
                        end
            end,
            {AllReward, NewLevReward} = lists:foldl(Fun, {[], LevReward}, CanGetLevReward),
            case AllReward =:= [] of
                true ->
                    {false, ?T("没有可领取的奖励")};
                _ ->
                    GL = format:val_to_gain(AllReward, holiday_new_war_order),
                    case role_gain:do_notice(Role, GL) of
                        {false, #gain{msg = Msg}} ->
                            {false, Msg};
                        {ok, NRole = #role{m_new_war_order = MWarOrder}} ->
                            log:log_gain(GL, Role, NRole, ?LS("运营活动_新版战令"), util:fbin("一键领取，等级~w，特权：~w，领取前~w", [Lev, RmbStatus, LevReward])),
                            NewRole = NRole#role{m_new_war_order = MWarOrder#m_new_war_order{lev_reward = NewLevReward}},
                            push_lev_reward(NewRole),
                            {ok, NewRole}
                    end
            end;
        _ ->
            {false, ?T("当前不在活动期间")}
    end;
take_lev_reward(Role = #role{m_new_war_order = #m_new_war_order{lev_reward = LevReward, period = Period, rmb_status = RmbStatus, period_lev = PLev}}, Id) ->
    {Lev, _} = calc_lev(Role),
    case Id > Lev of
        true ->
            {false, ?T("未达到领取等级")};
        _ ->
            case holiday_new_war_order_data:get_lev_reward({Period, Id, PLev}) of
                Reward = [_ | _] ->
                    case lists:keyfind(Id, 1, LevReward) of
                        false when RmbStatus == ?true -> %% 不存在普通奖励，则直接领付费奖励
                            RmbReward =  holiday_new_war_order_data:get_rmb_lev_reward({Period, Id, PLev}),
                            GL = format:val_to_gain(Reward ++ RmbReward, new_war_order_lev_reward),
                            case role_gain:do_notice(Role, GL) of
                                {false, #gain{msg = Msg}} ->
                                    {false, Msg};
                                {ok, NRole  = #role{m_new_war_order = MWarOrder}} ->
                                    NewLevReward = lists:keystore(Id, 1, LevReward, {Id, ?true, ?true}),
                                    NewRole = NRole#role{m_new_war_order = MWarOrder#m_new_war_order{lev_reward = NewLevReward}},
                                    log:log_gain(GL, Role, NewRole, ?LS("运营活动_新版战令"), util:fbin("领取普通和付费等级奖励 ~w", [Id])),
                                    push_lev_reward(NewRole),
                                    {ok, NewRole}
                            end;
                        false -> %% 先领取普通奖励
                            GL = format:val_to_gain(Reward, new_war_order_lev_reward),
                            case role_gain:do_notice(Role, GL) of
                                {false, #gain{msg = Msg}} ->
                                    {false, Msg};
                                {ok, NRole  = #role{m_new_war_order = MWarOrder}} ->
                                    NewLevReward = lists:keystore(Id, 1, LevReward, {Id, ?true, ?false}),
                                    NewRole = NRole#role{m_new_war_order = MWarOrder#m_new_war_order{lev_reward = NewLevReward}},
                                    log:log_gain(GL, Role, NewRole, ?LS("运营活动_新版战令"), util:fbin("领取普通等级奖励 ~w", [Id])),
                                    push_lev_reward(NewRole),
                                    {ok, NewRole}
                            end;
                        {_, ?true, ?false} when RmbStatus == ?true -> %% 领取付费奖励
                            case holiday_new_war_order_data:get_rmb_lev_reward({Period, Id, PLev}) of
                                RmbReward = [_ | _] ->
                                    GL = format:val_to_gain(RmbReward, new_war_order_lev_reward),
                                    case role_gain:do_notice(Role, GL) of
                                        {false, #gain{msg = Msg}} ->
                                            {false, Msg};
                                        {ok, NRole  = #role{m_new_war_order = MWarOrder}} ->
                                            NewLevReward = lists:keystore(Id, 1, LevReward, {Id, ?true, ?true}),
                                            NewRole = NRole#role{m_new_war_order = MWarOrder#m_new_war_order{lev_reward = NewLevReward}},
                                            log:log_gain(GL, Role, NewRole, ?LS("运营活动_新版战令"), util:fbin("领取付费等级奖励 ~w", [Id])),
                                            push_lev_reward(NewRole),
                                            {ok, NewRole}
                                    end;
                                _ ->
                                    {false, ?T("奖励不存在")}
                            end;
                        {_, ?true, ?false} ->
                            {false, ?T("未达到领取条件")};
                        _ ->
                            {false, ?T("奖励已领取")}
                    end;
                _ ->
                    case lists:keyfind(Id, 1, LevReward) of
                        false when RmbStatus == ?true -> %% 不存在普通奖励，则直接领付费奖励
                            case holiday_new_war_order_data:get_rmb_lev_reward({Period, Id, PLev}) of
                                RmbReward = [_ | _] ->
                                    GL = format:val_to_gain(RmbReward, new_war_order_lev_reward),
                                    case role_gain:do_notice(Role, GL) of
                                        {false, #gain{msg = Msg}} ->
                                            {false, Msg};
                                        {ok, NRole  = #role{m_new_war_order = MWarOrder}} ->
                                            NewLevReward = lists:keystore(Id, 1, LevReward, {Id, ?true, ?true}),
                                            NewRole = NRole#role{m_new_war_order = MWarOrder#m_new_war_order{lev_reward = NewLevReward}},
                                            log:log_gain(GL, Role, NewRole, ?LS("运营活动_新版战令"), util:fbin("领取付费等级奖励 ~w", [Id])),
                                            push_lev_reward(NewRole),
                                            {ok, NewRole}
                                    end;
                                _ ->
                                    {false, ?T("奖励不存在")}
                            end;
                        {_, ?true, ?true} ->
                            {false, ?T("奖励已领取")};
                        _ ->
                            {false, ?T("未达到领取条件")}
                    end
            end
    end.

%% @doc 提交任务
-spec commit_quest(#role{}, Id::pos_integer()) -> {false, binary()} | {ok, #role{}}.
commit_quest(Role = #role{m_new_war_order = #m_new_war_order{quest_list = QuestList}}, Id) ->
    case holiday_new_war_order_data:get_reward(Id) of
        Items when is_list(Items) ->
            case lists:keyfind(Id, #quest.id, QuestList) of
                #quest{finish = ?quest_status_reward} ->
                    {false, ?T("任务已提交")};
                Q = #quest{finish = ?quest_status_true} ->
                    GL = format:val_to_gain(Items, holiday_new_war_order_quest),
                    case role_gain:do_notice(Role, GL) of
                        {false, #gain{msg = Msg}} ->
                            {false, Msg};
                        {ok, Role1  = #role{m_new_war_order = MWarOrder}} ->
                            NewQuest = Q#quest{finish = ?quest_status_reward},
                            NewQuestList = lists:keyreplace(Id, #quest.id, QuestList, NewQuest),
                            NRole = Role1#role{m_new_war_order = MWarOrder#m_new_war_order{quest_list = NewQuestList}},
                            push_quest(NRole, [NewQuest]),
                            log:log_gain(GL, Role, NRole, ?LS("运营活动_新版战令"), util:fbin("id:~w", [Id])),
                            {ok, NRole}
                    end;
                #quest{} ->
                    {false, ?T("任务未完成")};
                _ ->
                    {false, ?T("任务不存在")}
            end;
        _ ->
            {false, ?T("配置数据不存在")}
    end.

%% @doc 未领取奖励补发
reissue_award(Role = #role{m_new_war_order = #m_new_war_order{quest_list = []}}, _) ->  %% 若任务列表为空，则不存在补发
    {Role, []};
reissue_award(Role = #role{m_new_war_order = #m_new_war_order{period = Period, period_day = PeriodDay, quest_list = QuestList}}, 0) -> %% 同周期跨天补发
    ExpItemId = holiday_new_war_order_data:get_exp_item(Period),
    Now = date:unixtime(),
    {RestQuestList, OverdueQL} = lists:partition(fun(#quest{end_time = EndTime}) -> EndTime > Now end, QuestList),
    GrowFun = fun(#quest{id = QuestId, finish = ?quest_status_true}, {AccMailItem, AccExpItem}) ->
            AwardList =
            case holiday_new_war_order_data:get_reward(QuestId) of
                List when is_list(List) ->
                    List;
                _ ->
                    []
            end,
            {ExpAward, MailAward} = lists:partition(fun({ItemId, _}) -> ItemId =:= ExpItemId end, AwardList),
            NewAccItem = item_lib:merge(MailAward, AccMailItem),
            NewExpItem = item_lib:merge(ExpAward, AccExpItem),
            {NewAccItem, NewExpItem};
        (_, DataT) ->
            DataT
    end,
    {MailItem, ExpItem} = lists:foldl(GrowFun, {[], []}, OverdueQL),
    NRole =
        case MailItem of
            [_ | _] ->
                {Assets, Items} = format:split_assets_items(MailItem),
                PeriodName = holiday_new_war_order_data:period_name(Period),
                {ok, RoleT} = mail:add(Role, {util:fbin("~ts奖励补发", [PeriodName]), util:fbin("亲爱的冒险者大人, 以下是您~ts活动中未领取的奖励，请查收", [PeriodName]), Assets, Items, ?T("战令活动"), ?day_s + date:unixtime()}),
                RoleT;
            _ ->
                Role
        end,
    Gain = format:val_to_gain(ExpItem, holiday_new_war_order),
    NewRole  = #role{m_new_war_order = MWarOrder} = case role_gain:do(NRole, Gain) of
                  {false, _} ->
                      ?ERR("【~w】无法领取新版战令补发奖励~w", [Role#role.name, ExpItem]),
                      NRole;
                  {ok, NRoleT} ->
                      log:log_gain(Gain, Role, NRoleT, ?LS("运营活动_新版战令"), util:fbin("领取跨日补发奖励 ~w ~w", [Period, PeriodDay])),
                      NRoleT
              end,
    {NewRole#role{m_new_war_order = MWarOrder#m_new_war_order{quest_list = RestQuestList}}, OverdueQL};
reissue_award(Role = #role{m_new_war_order = #m_new_war_order{period = Period, period_day = PeriodDay, period_lev = PLev, quest_list = QuestList, lev_reward = LevReward, rmb_status = RmbStatus}}, 1) -> %% 不同周期补发
    ExpItemId = holiday_new_war_order_data:get_exp_item(Period),
    GrowFun = fun(#quest{id = QuestId, finish = ?quest_status_true}, {AccMailItem, AccExpItem}) ->
            AwardList = case holiday_new_war_order_data:get_reward(QuestId) of
                            List when is_list(List) ->
                                List;
                            _ ->
                                []
                        end,
            {ExpAward, MailAward} = lists:partition(fun({ItemId, _}) -> ItemId =:= ExpItemId end, AwardList),
            NewAccItem = item_lib:merge(MailAward, AccMailItem),
            NewExpItem = item_lib:merge(ExpAward, AccExpItem),
            {NewAccItem, NewExpItem};
        (_, DataT) ->
            DataT
    end,
    {MailItem, ExpItem} = lists:foldl(GrowFun, {[], []}, QuestList),
    Gain = format:val_to_gain(ExpItem, holiday_new_war_order),
    NRole = case role_gain:do(Role, Gain) of  %% 先领取经验道具，后根据最新经验领取等级奖励
                {false, _} ->
                    ?ERR("【~w】无法领取新版战令补发奖励~w", [Role#role.name, ExpItem]),
                    Role;
                {ok, NRoleT} ->
                    log:log_gain(Gain, Role, NRoleT, ?LS("运营活动_新版战令"), util:fbin("领取战令补发经验奖励 ~w ~w", [Period, PeriodDay])),
                    NRoleT
            end,
    {NewLev, _} = calc_lev(NRole),
    CanGetLevReward = [LevCfg || LevCfg <- holiday_new_war_order_data:lev_reward_list(Period), NewLev >= LevCfg],
    Fun = fun(LevT, {AllRewardT, LevRewardT}) ->
        RewardT = holiday_new_war_order_data:get_lev_reward({Period, LevT, PLev}),
        RmbRewardT = holiday_new_war_order_data:get_rmb_lev_reward({Period, LevT, PLev}),
        case lists:keyfind(LevT, 1, LevRewardT) of
            false ->  %% 本等级级都没有领取过
                case RmbStatus == ?true of
                    true -> %% 可领取付费奖励
                        Reward1 = item_lib:merge(RewardT, RmbRewardT),
                        NAllRewardT = item_lib:merge(Reward1, AllRewardT),
                        NLevRewardT = lists:keystore(LevT, 1, LevRewardT, {LevT, ?true, ?true}),
                        {NAllRewardT, NLevRewardT};
                    _ ->
                        NAllRewardT = item_lib:merge(RewardT, AllRewardT),
                        NLevRewardT = lists:keystore(LevT, 1, LevRewardT, {LevT, ?true, ?false}),
                        {NAllRewardT, NLevRewardT}
                end;
            {_, ?true, ?false} when RmbStatus == ?true ->  %% 付费奖励未领取
                NAllRewardT = item_lib:merge(RmbRewardT, AllRewardT),
                NLevRewardT = lists:keystore(LevT, 1, LevRewardT, {LevT, ?true, ?true}),
                {NAllRewardT, NLevRewardT};
            _ ->  %% 其他情况没有可领取的奖励
                {AllRewardT, LevRewardT}
        end
    end,
    {AllReward, _} = lists:foldl(Fun, {[], LevReward}, CanGetLevReward),
    NewMailItem = item_lib:merge(AllReward, MailItem),
    NewRole0 = #role{m_new_war_order = MWarOrder} =
        case NewMailItem of
            [_ | _] ->
                {Assets, Items} = format:split_assets_items(NewMailItem),
                PeriodName = holiday_new_war_order_data:period_name(Period),
                {ok, RoleT} = mail:add(NRole, {util:fbin("~ts奖励补发", [PeriodName]), util:fbin("亲爱的冒险者大人, 以下是您~ts活动中未领取的奖励，请查收", [PeriodName]), Assets, Items, ?T("战令活动"), ?day_s + date:unixtime()}),
                RoleT;
            _ ->
                NRole
        end,
    NewRole = del_holiday_assets(NewRole0, ExpItemId),
    {NewRole#role{m_new_war_order = MWarOrder#m_new_war_order{quest_list = [], lev_reward = [], rmb_status = ?false, card = []}}, QuestList}.

del_holiday_assets(Role = #role{holiday_assets = HolidayAssets}, ExpItemId) ->
    NewHolidayAssets = lists:keydelete(ExpItemId, 1, HolidayAssets),
    Role#role{holiday_assets = NewHolidayAssets}.

%% @doc 删除跨天任务触发器
-spec del_quest([#quest{}], #role{}) -> {[#quest{}], #role{}}.
del_quest([], Role) -> Role;
del_quest([#quest{progress = Progress}|Other], Role) ->
    Tids = [Tid || #quest_progress{finish = ?false, trigger = Tid} <- Progress, is_tuple(Tid)],
    NewRole = role_trigger:del(Tids, Role),
    del_quest(Other, NewRole).

%% @doc 检查新任务
check_new_quest(Role = #role{m_new_war_order = #m_new_war_order{period = Period, period_day = PeriodDay, day_lev = DayLev, week_lev = WeekLev}}, StartTime) ->
    WeekQuestList = [W || W = #new_war_order_data{min_day = MinDay, max_day = MaxDay, min_lev = MinLev, max_lev = MaxLev} <- holiday_new_war_order_data:week_quest_list(Period), PeriodDay >= MinDay, PeriodDay =< MaxDay, WeekLev >= MinLev, WeekLev =< MaxLev],
    DayQuestList = [W || W = #new_war_order_data{min_lev = MinLev, max_lev = MaxLev} <- holiday_new_war_order_data:day_quest_list({Period, PeriodDay}), DayLev >= MinLev, DayLev =< MaxLev],
    case DayQuestList ++ WeekQuestList of
        QuestL = [_ | _] ->
            do_check_new_quest(QuestL, StartTime, Role);
        _ ->
            Role
    end.
do_check_new_quest([], _, Role) ->
    Role;
do_check_new_quest([#new_war_order_data{quest_type = QuestType, day = Day, max_day = WeekMaxDay, goal_id = Id, progress = Progress} | T], StartTime, Role = #role{m_new_war_order = MWarOrder = #m_new_war_order{end_time = EndTime, quest_list = QuestList}}) ->
    case lists:keymember(Id, #quest.id, QuestList) of
        true ->
            do_check_new_quest(T, StartTime, Role);
        _ ->
            Progress1 = quest_prog_init:do(Role, Progress, Id),
            Finish = case [false || #quest_progress{finish = ?false} <- Progress1] of
                         [] -> ?true;
                         _ -> ?false
                     end,
            QuestEndTimeT = if
                               QuestType == ?quest_new_war_order_daily-> StartTime + ?day_s(Day) - 1;
                               QuestType == ?quest_new_war_order_week -> StartTime + ?day_s(WeekMaxDay) - 1;
                               true -> EndTime
                           end,
            QuestEndTime = min(QuestEndTimeT, EndTime),
            {NewProgress, Role1} = quest:load_progress(Progress1, holiday_new_war_order, Id, [], Role),
            NewQuest = #quest{id = Id, finish = Finish, progress = NewProgress, type = QuestType, end_time = QuestEndTime},
            NewQuestList = [NewQuest | QuestList],
            NRole = Role1#role{m_new_war_order = MWarOrder#m_new_war_order{quest_list = NewQuestList}},
            do_check_new_quest(T, StartTime, NRole)
    end.

%% 计算当前等级和经验
calc_lev(#role{holiday_assets = HolidayAssets, m_new_war_order = #m_new_war_order{period = Period, period_lev = PLev}}) ->
    ItemId = holiday_new_war_order_data:get_exp_item(Period),
    case lists:keyfind(ItemId, 1, HolidayAssets) of
        {_, Exp} ->
            Lev = case holiday_new_war_order_data:get_lev({Period, Exp, PLev}) of
                      LevT when is_integer(LevT) -> LevT;
                      _ -> 0
                  end,
            {Lev, Exp};
        _ ->
            Lev = case holiday_new_war_order_data:get_lev({Period, 0, PLev}) of
                      LevT when is_integer(LevT) -> LevT;
                      _ -> 0
                  end,
            {Lev, 0}
    end.

%% 设置图标
set_activity_status(Period, Status, Args) ->
    case holiday_new_war_order_data:get_icon(Period) of
        Icon when is_integer(Icon) ->
            activity_self:set_activity(Icon, Status, Args);
        _ -> skip
    end.

%% 检查这个充值ID对应的礼包是否可购买,true为可以购买
-spec is_charge_new_war_order(#role{}, pos_integer()) -> boolean().
is_charge_new_war_order(#role{m_new_war_order = #m_new_war_order{period = Period, card = CardL}}, ChargeId) ->
    case holiday_new_war_order_data:charge({Period, ChargeId}) of
        CardId when is_integer(CardId) ->
            case Period =:= 0 of
                false -> %% 当前仍在活动
                    case lists:keyfind(CardId, 1, CardL) of
                        false -> true;
                        _ -> false
                    end;
                _ -> false
            end;
        _ -> true
    end.
