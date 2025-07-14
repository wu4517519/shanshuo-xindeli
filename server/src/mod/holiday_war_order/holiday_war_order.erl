%%----------------------------------------------------
%% 战令
%%
%% @author 
%%----------------------------------------------------
-module(holiday_war_order).
-export([
    gm_reset_wrong_period/1
    ,close_ico/0
    ,close_ico/1
    ,gm_reload/1
    ,init/0
    ,zero_flush/1
    ,login/1
    ,fire/2
    ,push_quest/1
    ,push_lev_reward/1
    ,push_change_lev/2
    ,push_gift/1
    ,update_quest/3
    ,commit_quest/2
    ,take_lev_reward/2
    ,take_ext_reward/1
    ,buy_ext_exp/2
    ,is_charge_war_order/2
]).
-export([
    gm_login/1
]).
-include("common.hrl").
-include("role.hrl").
-include("war_order.hrl").
-include("quest.hrl").
-include("gain.hrl").
-include("log.hrl").
-include("activity.hrl").
-include("assets.hrl").

%% 修正任务
gm_login(Role = #role{m_war_order = #m_war_order{quest_list = QuestList}}) ->
    Role1 = #role{m_war_order = MWarOrder = #m_war_order{quest_list = QuestList1}} = del_quest(QuestList, Role),
    QuestList2 = quest_revise:do_list(Role1, holiday_war_order, QuestList1),
    {NewQuestList, NRole = #role{m_war_order = MWarOrder}} = quest:load_quest(QuestList2, [], holiday_war_order, Role1),
    NRole1 = NRole#role{m_war_order = MWarOrder#m_war_order{quest_list = NewQuestList}},
    {_, _, StartTime, _} = calc_day(NRole1),
    NRole2 = check_new_quest(NRole1, StartTime),
    {ok, NRole2}.

%% 修正2019/5/31号有人在战令空档期居然充值了战令礼包，还把1~10的奖励给领了的特殊情况
gm_reset_wrong_period(Role = #role{m_war_order = MWarOrder = #m_war_order{period = Period, card = CardL}, holiday_assets = HolidayAssets}) ->
    case Period == 1 of
        true ->
            NewCardL = util:if_true(CardL == [{101, 1}], [{1101, 1}], CardL),
            NewMWarOrder = MWarOrder#m_war_order{card = NewCardL, lev_reward = [], exp_num = 0, exp_status = ?false},
            NewHolidayAssets = lists:keydelete(80224, 1, HolidayAssets),
            NRole = Role#role{m_war_order = NewMWarOrder, holiday_assets = NewHolidayAssets},
            {ok, NRole};
        _ ->
            {ok, Role}
    end.

%% 假如有个万一，就用这个关入口
close_ico() ->
    role_group:apply(world, {?MODULE, close_ico, []}).
close_ico(Role) ->
    set_activity_status(2, ?activity_status_end, []),
    {ok, Role}.


%% 修正任务时间，仅用于测试
-spec gm_reload(#role{}) -> {ok, #role{}}.
gm_reload(Role = #role{m_war_order = MWarOrder = #m_war_order{period = OldPeriod, quest_list = QuestList}}) ->
    {Period, _PeriodDay, StartTime, EndTime} = calc_day(Role),
    if
        Period =:= 0 -> %% 已经进入了空档期
            NewQuestList = [Q#quest{end_time = 0} || Q = #quest{} <- QuestList],
            NRole = Role#role{m_war_order = MWarOrder#m_war_order{quest_list = NewQuestList}},
            zero_flush(NRole);
        Period =:= OldPeriod ->  %% 在同一期内，活动偏移测试
            NewQuestList = do_gm_reload(QuestList, StartTime, EndTime, []),
            NRole = Role#role{m_war_order = MWarOrder#m_war_order{quest_list = NewQuestList}},
            zero_flush(NRole);
        true ->
            {ok, Role}
    end.
do_gm_reload([], _, _, QuestList) ->
    QuestList;
do_gm_reload([Quest = #quest{id = Id} | T], StartTime, EndTime, QuestList) ->
    case holiday_war_order_data:get_quest(Id) of
        #war_order_data{quest_type = QuestType, day = Day, max_day = WeekMaxDay} ->
            NewEndTimeT = if
                             QuestType == ?quest_war_order_daily-> StartTime + ?day_s(Day) - 1;
                             QuestType == ?quest_war_order_week -> StartTime + ?day_s(WeekMaxDay) - 1;
                             true -> EndTime
                         end,
            NewEndTime = min(NewEndTimeT, EndTime),
            NewQuest = Quest#quest{end_time = NewEndTime},
            do_gm_reload(T, StartTime, EndTime, [NewQuest | QuestList]);
        _ ->
            do_gm_reload(T, StartTime, EndTime, QuestList)
    end.

%% 初始化
-spec init() -> #m_war_order{}.
init() -> #m_war_order{}.

%% 零点更新
zero_flush(Role = #role{m_war_order = #m_war_order{period = OldPeriod, quest_list = QuestList}}) ->
    {Period, PeriodDay, StartTime, EndTime} = calc_day(Role),
    OpenCond = holiday_war_order_data:open_cond(Period),
    Flag = case role_misc:check_open_cond(OpenCond, Role) of
               true -> true;
               _ -> false
           end,
    if
        Period =:= 0 orelse Flag =/= true ->
            %% 当前没有开启战令活动
            case QuestList =/= [] of
                true -> %% 若有上一期的剩余，则走补发流程
                    {NRole, DelQuestList} = reissue_award(Role, 1),
                    NewRole = del_quest(DelQuestList, NRole),
                    set_activity_status(OldPeriod, ?activity_status_end, []),
                    push_gift(NewRole),
                    {ok, NewRole};
                _ ->
                    {ok, Role}
            end;
        OldPeriod > Period ->
            %% 开始期数大于当前期数 代表居然提前进入了活动期？理论上来说不会到这里来
            {ok, Role};
        OldPeriod =/= Period ->
            %% 期数小于当前期数 代表旧期数已结束，开启新期数活动
            {NRole, DelQuestList}= reissue_award(Role, 1),
            NRole1 = #role{m_war_order = MWarOrder} = del_quest(DelQuestList, NRole),
            NRole2 = NRole1#role{m_war_order = MWarOrder#m_war_order{period = Period, period_day = PeriodDay, end_time = EndTime, exp_status = ?false}},
            NewRole = check_new_quest(NRole2, StartTime),
            set_activity_status(OldPeriod, ?activity_status_end, []),
            set_activity_status(Period, ?activity_status_start, []),
            push_gift(NewRole),
            push_quest(NewRole),
            {ok, NewRole};
        true -> %% 同一期内的
            {Role1, DelQuestList} = reissue_award(Role, 0),
            NRole = #role{m_war_order = MWarOrder} = del_quest(DelQuestList, Role1),
            NRole1 = NRole#role{m_war_order = MWarOrder#m_war_order{period_day = PeriodDay, end_time = EndTime, exp_status = ?false}},
            NewRole = check_new_quest(NRole1, StartTime),
            set_activity_status(Period, ?activity_status_start, []),
            push_gift(NewRole),
            {ok, NewRole}
    end.

%% 登陆处理
-spec login(#role{}) -> {ok, #role{}}.
login(Role = #role{m_war_order = #m_war_order{period = OldPeriod, period_day = OldPeriodDay, quest_list = QuestList}}) ->
    {Period, PeriodDay, StartTime, EndTime} = calc_day(Role),
    OpenCond = holiday_war_order_data:open_cond(Period),
    Flag = case role_misc:check_open_cond(OpenCond, Role) of
               true -> true;
               _ -> false
           end,
    if
        Period =:= 0 orelse Flag =/= true ->
            %% 当前没有开启战令活动
            case QuestList =/= [] of
                true -> %% 若有上一期的剩余，则走补发流程
                    {NewRole, _} = reissue_award(Role, 1),
                    {ok, NewRole};
                _ ->
                    {ok, Role}
            end;
        OldPeriod > Period ->
            %% 开始期数大于当前期数 代表居然提前进入了活动期？理论上来说不会到这里来
            {ok, Role};
        OldPeriod =/= Period ->
            %% 期数小于当前期数 代表旧期数已结束，开启新期数活动
            {NRole = #role{m_war_order = MWarOrder}, _}= reissue_award(Role, 1),
            NRole1 = NRole#role{m_war_order = MWarOrder#m_war_order{period = Period, period_day = PeriodDay, end_time = EndTime}},
            NewRole = check_new_quest(NRole1, StartTime),
            set_activity_status(Period, ?activity_status_start, []),
            {ok, NewRole};
        true -> %% 同一期内的
            case OldPeriodDay =:= PeriodDay of %% 同一天
                true ->
                    QuestList1 = quest_revise:do_list(Role, holiday_war_order, QuestList),
                    {NewQuestList, Role1 = #role{m_war_order = MWarOrder}} = quest:load_quest(QuestList1, [], holiday_war_order, Role),
                    NewRole = check_new_quest(Role1#role{m_war_order = MWarOrder#m_war_order{quest_list = NewQuestList, end_time = EndTime}}, StartTime),
                    set_activity_status(Period, ?activity_status_start, []),
                    {ok, NewRole};
                _ ->
                    {Role1 = #role{m_war_order = #m_war_order{quest_list = QuestList1}}, _} = reissue_award(Role, 0),
                    QuestList2 = quest_revise:do_list(Role1, holiday_war_order, QuestList1),
                    {NewQuestList, NRole = #role{m_war_order = MWarOrder}} = quest:load_quest(QuestList2, [], holiday_war_order, Role1),
                    NRole1 = NRole#role{m_war_order = MWarOrder#m_war_order{period_day = PeriodDay, end_time = EndTime, quest_list = NewQuestList}},
                    NewRole = check_new_quest(NRole1, StartTime),
                    set_activity_status(Period, ?activity_status_start, []),
                    {ok, NewRole}
            end
    end.

%% @doc 激活
-spec fire(#role{}, map()) -> {ok, #role{}}.
fire(Role = #role{name = Name, m_war_order = MWarOrder = #m_war_order{card = CardL}}, Opt = #{sn := Sn, package_id := PackageId, money := Money}) ->
    {Period, _PeriodDay, _StartTime, _EndTime} = calc_day(Role),
    case holiday_war_order_data:charge({Period, PackageId}) of
        CardId when is_integer(CardId) ->
            case lists:keyfind(CardId, 1, CardL) of
                false ->
                    Reward =  holiday_war_order_data:get_card_award({Period, CardId}),
                    Gain = format:val_to_gain(Reward, holiday_war_order),
                    case role_gain:do_notice(Role, Gain) of
                        {false, _} ->
                            ?ERR("~w领取战令礼包~w失败", [Role#role.name, CardId]),
                            {ok, Role};
                        {ok, Role1} ->
                            NewCardL = lists:keystore(CardId, 1, CardL, {CardId, 1}),
                            NewRole = Role1#role{m_war_order = MWarOrder#m_war_order{card = NewCardL, rmb_status = ?true}},
                            log:log_gain(Gain, Role, NewRole, ?LS("运营活动_战令"), util:fbin("战令进阶卡:~w", [CardId])),
                            notice:broadcast(rumor_left_top, color:msg(?T("恭喜~ts玩家激活~ts进阶奖励，冒险大陆再添一位冒险勇士！"), [{role, Name}, holiday_war_order_data:period_name(Period)])),
                            push_gift(NewRole),
                            {ok, NewRole}
                    end;
                _ ->
                    {ok, NRole, _} = charge_lib:to_gold(Role, Opt),
                    log:log_assets(gold, Role, NRole, ?LS("运营活动_战令"), util:fbin("战令活动充值:money=~w,sn=~ts package_id=~w", [Money, Sn, PackageId])),
                    {ok, NRole}
            end;
        _ ->
            %% 要是有人在不开活动期间充值了这个档位，只能联系客服特殊处理了
            {ok, Role}
    end.

%% @doc 任务进度更新
-spec update_quest(#role{}, #quest{}, #quest_progress{}) -> #role{}.
update_quest(Role = #role{m_war_order = MWarOrder = #m_war_order{quest_list = QuestList}}, Q = #quest{id = QuestId, progress = P}, Progress = #quest_progress{id = ProgressId}) ->
    NewP = lists:keyreplace(ProgressId, #quest_progress.id, P, Progress),
    case [false || #quest_progress{finish = ?false} <- NewP] of
        [] -> %% 所有进度完成 本成就可提交
            NewQuest = Q#quest{progress = NewP, finish = ?true},
            NewQuestList = lists:keyreplace(QuestId, #quest.id, QuestList, NewQuest),
            NewRole = Role#role{m_war_order = MWarOrder#m_war_order{quest_list = NewQuestList}},
            push_quest(NewRole, [NewQuest]),
            NewRole;
        _ -> %% 有进度没完成 还不能提交
            NewQuest = Q#quest{progress = NewP},
            NewQuestList = lists:keyreplace(QuestId, #quest.id, QuestList, NewQuest),
            push_quest(Role, [NewQuest]),
            Role#role{m_war_order = MWarOrder#m_war_order{quest_list = NewQuestList}}
    end.

%% @doc 推送任务信息
-spec push_quest(#role{}) -> ok.
push_quest(Role = #role{m_war_order = #m_war_order{quest_list = QuestList, period = Period, period_day = PeriodDay, end_time = EndTime, rmb_status = RmbStatus, exp_status = ExpStatus}}) ->
    CliList = [to_cli(I) || I = #quest{} <- QuestList],
    {Lev, Exp} = calc_lev(Role),
    sys_conn:pack_send(25300, {Period, PeriodDay, EndTime, Lev, Exp, RmbStatus, ExpStatus, CliList}),
    ok.

%% @doc 推送任务信息
-spec push_quest(#role{}, list()) -> ok.
push_quest(_Role, List) ->
    CliList = [to_cli(I) || I <- List],
    sys_conn:pack_send(25301, {CliList}),
    ok.
to_cli(#quest{id = Id, finish = Finish, type = Type, end_time = EndTime, progress = [#quest_progress{target_val = TarVal, value = Val}]}) ->
    {Id, Type, Finish, TarVal, Val, EndTime};
to_cli(#quest{id = Id, type = Type, finish = Finish, progress = []}) ->
    {Id, Type, Finish, 1, 1, 0}.

%% @doc 推送等级变化
-spec push_change_lev(#role{}, pos_integer()) -> ok.
push_change_lev(Role = #role{m_war_order = #m_war_order{period = Period}}, ItemId) ->
    NeedItemId = holiday_war_order_data:get_exp_item(Period),
    case ItemId =:= NeedItemId of
        true ->
            {Lev, Exp} = calc_lev(Role),
            sys_conn:pack_send(25305, {Lev, Exp}),
            ok;
        _ ->
            ok
    end.

%% @doc 推送等级奖励
-spec push_lev_reward(#role{}) -> ok.
push_lev_reward(Role = #role{m_war_order = #m_war_order{lev_reward = LevReward}}) ->
    {Lev, _} = calc_lev(Role),
    sys_conn:pack_send(25303, {Lev, LevReward}),
    ok.

%% 推送进阶卡情况
-spec push_gift(#role{}) -> ok.
push_gift(#role{m_war_order = #m_war_order{rmb_status = RmbStatus, exp_status = ExpStatus, card = CardL}}) ->
    sys_conn:pack_send(25306, {RmbStatus, ExpStatus, CardL}),
    ok.

%% @doc 领取等级奖励
-spec take_lev_reward(#role{}, pos_integer()) -> {ok, #role{}} | {false, bitstring()}.
take_lev_reward(Role = #role{m_war_order = MWarOrder = #m_war_order{lev_reward = LevReward, period = Period, rmb_status = RmbStatus}}, 0) ->  %% 一键领取
    {Lev, _} = calc_lev(Role),
    case holiday_war_order_data:lev_reward_list(Period) of
        LevRewardCfg = [_ | _] ->
            CanGetLevReward = [LevCfg || LevCfg <- LevRewardCfg, Lev >= LevCfg],
            Fun = fun(LevT, {AllRewardT, LevRewardT}) ->
                        RewardT = holiday_war_order_data:get_lev_reward({Period, LevT}),
                        RmbRewardT = holiday_war_order_data:get_rmb_lev_reward({Period, LevT}),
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
                    GL = format:val_to_gain(AllReward, holiday_war_order),
                    case role_gain:do_notice(Role, GL) of
                        {false, #gain{msg = Msg}} ->
                            {false, Msg};
                        {ok, NRole} ->
                            log:log_gain(GL, Role, NRole, ?LS("运营活动_战令"), util:fbin("一键领取，等级~w，特权：~w，领取前~w", [Lev, RmbStatus, LevReward])),
                            NewRole = NRole#role{m_war_order = MWarOrder#m_war_order{lev_reward = NewLevReward}},
                            push_lev_reward(NewRole),
                            {ok, NewRole}
                    end
            end;
        _ ->
            {false, ?T("当前不在活动期间")}
    end;
take_lev_reward(Role = #role{m_war_order = MWarOrder = #m_war_order{lev_reward = LevReward, period = Period, rmb_status = RmbStatus}}, Id) ->
    {Lev, _} = calc_lev(Role),
    case Id > Lev of
        true ->
            {false, ?T("未达到领取等级")};
        _ ->
            case holiday_war_order_data:get_lev_reward({Period, Id}) of
                Reward = [_ | _] ->
                    case lists:keyfind(Id, 1, LevReward) of
                        false when RmbStatus == ?true -> %% 不存在普通奖励，则直接领付费奖励
                            RmbReward =  holiday_war_order_data:get_rmb_lev_reward({Period, Id}),
                            GL = format:val_to_gain(Reward ++ RmbReward, war_order_lev_reward),
                            case role_gain:do_notice(Role, GL) of
                                {false, #gain{msg = Msg}} ->
                                    {false, Msg};
                                {ok, NRole} ->
                                    NewLevReward = lists:keystore(Id, 1, LevReward, {Id, ?true, ?true}),
                                    NewRole = NRole#role{m_war_order = MWarOrder#m_war_order{lev_reward = NewLevReward}},
                                    log:log_gain(GL, Role, NewRole, ?LS("运营活动_战令"), util:fbin("领取普通和付费等级奖励 ~w", [Id])),
                                    push_lev_reward(NewRole),
                                    {ok, NewRole}
                            end;
                        false -> %% 先领取普通奖励
                            GL = format:val_to_gain(Reward, war_order_lev_reward),
                            case role_gain:do_notice(Role, GL) of
                                {false, #gain{msg = Msg}} ->
                                    {false, Msg};
                                {ok, NRole} ->
                                    NewLevReward = lists:keystore(Id, 1, LevReward, {Id, ?true, ?false}),
                                    NewRole = NRole#role{m_war_order = MWarOrder#m_war_order{lev_reward = NewLevReward}},
                                    log:log_gain(GL, Role, NewRole, ?LS("运营活动_战令"), util:fbin("领取普通等级奖励 ~w", [Id])),
                                    push_lev_reward(NewRole),
                                    {ok, NewRole}
                            end;
                        {_, ?true, ?false} when RmbStatus == ?true -> %% 领取付费奖励
                            case holiday_war_order_data:get_rmb_lev_reward({Period, Id}) of
                                RmbReward = [_ | _] ->
                                    GL = format:val_to_gain(RmbReward, war_order_lev_reward),
                                    case role_gain:do_notice(Role, GL) of
                                        {false, #gain{msg = Msg}} ->
                                            {false, Msg};
                                        {ok, NRole} ->
                                            NewLevReward = lists:keystore(Id, 1, LevReward, {Id, ?true, ?true}),
                                            NewRole = NRole#role{m_war_order = MWarOrder#m_war_order{lev_reward = NewLevReward}},
                                            log:log_gain(GL, Role, NewRole, ?LS("运营活动_战令"), util:fbin("领取付费等级奖励 ~w", [Id])),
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
                            case holiday_war_order_data:get_rmb_lev_reward({Period, Id}) of
                                RmbReward = [_ | _] ->
                                    GL = format:val_to_gain(RmbReward, war_order_lev_reward),
                                    case role_gain:do_notice(Role, GL) of
                                        {false, #gain{msg = Msg}} ->
                                            {false, Msg};
                                        {ok, NRole} ->
                                            NewLevReward = lists:keystore(Id, 1, LevReward, {Id, ?true, ?true}),
                                            NewRole = NRole#role{m_war_order = MWarOrder#m_war_order{lev_reward = NewLevReward}},
                                            log:log_gain(GL, Role, NewRole, ?LS("运营活动_战令"), util:fbin("领取付费等级奖励 ~w", [Id])),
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

%% 领取额外奖励包
-spec take_ext_reward(#role{}) -> {ok, #role{}} | {false, bitstring()}.
take_ext_reward(Role = #role{m_war_order = MWarOrder = #m_war_order{rmb_status = RmbStatus, exp_num = ExpNum, period = Period, exp_status = ExpStatus}}) ->
    case holiday_war_order_data:get_exp_item(Period) of
        ItemId when is_integer(ItemId) ->
            DayExp = holiday_war_order_data:get_day_exp(Period),
            if
                RmbStatus == ?false -> {false, ?T("激活特权领取")};
                ExpStatus == ?true -> {false, ?T("本日已领取该奖励")};
                RmbStatus == ?true andalso ExpStatus == ?false ->
                    GL = format:val_to_gain([{ItemId, DayExp}], holiday_war_order),
                    case role_gain:do_notice(Role, GL) of
                        {false, #gain{msg = Msg}} ->
                            {false, Msg};
                        {ok, Role1} ->
                            NRole = Role1#role{m_war_order = MWarOrder#m_war_order{exp_status = ?true, exp_num = ExpNum + 1}},
                            log:log_gain(GL, Role, NRole, ?LS("运营活动_战令"), ?T("领取每日额外经验")),
                            push_gift(NRole),
                            {ok, NRole}
                    end;
                true ->
                    {false, ?T("无法领取奖励")}
            end;
        _ ->
            {false, ?T("不可领取")}
    end.

%% 购买经验
-spec buy_ext_exp(#role{}, pos_integer()) -> {ok, #role{}} | {false, bitstring()}.
buy_ext_exp(Role = #role{m_war_order = #m_war_order{period = Period}}, BuyLev) ->
    {Lev, _} = calc_lev(Role),
    NewLev = BuyLev + Lev,
    case holiday_war_order_data:get_exp_item(Period) of
        ExpId when is_integer(ExpId) ->
            case holiday_war_order_data:get_lev_exp({Period, NewLev}) of
                NeedExp when is_integer(NeedExp) ->
                    BuyExp = BuyLev * 1000,
                    ExpVal = holiday_war_order_data:get_exp_val(Period),  %% 每10个的单价
                    NewExpVal = [{?assets_gold, util:round(BuyLev * 1000 * ExpVal / 10)}],
                    case ExpVal =< 0 of
                        true ->
                            {false, ?T("购买有误")};
                        _ ->
                            Loss = format:val_to_loss(NewExpVal, holiday_war_order),
                            Gain = format:val_to_gain([{ExpId, BuyExp}], holiday_war_order),
                            GL = Gain ++ Loss,
                            case role_gain:do_notice(Role, GL) of
                                {false, #gain{msg = Msg}} ->
                                    {false, Msg};
                                {false, #loss{msg = Msg}} ->
                                    {false, Msg};
                                {ok, NRole} ->
                                    log:log_gain(GL, Role, NRole, ?LS("运营活动_战令"), util:fbin("购买经验，当前~w级，购买~w级，经验~w", [Lev, BuyLev, BuyExp])),
                                    {ok, NRole}
                            end
                    end;
                _ ->
                    {false, ?T("超出购买的等级限制")}
            end;
        _ ->
            {false, ?T("当前未开启战令活动")}
    end.

%% @doc 提交任务
-spec commit_quest(#role{}, Id::pos_integer()) -> {false, binary()} | {ok, #role{}}.
commit_quest(Role = #role{m_war_order = MWarOrder = #m_war_order{quest_list = QuestList}}, Id) ->
    case holiday_war_order_data:get_reward(Id) of
        Items when is_list(Items) ->
            case lists:keyfind(Id, #quest.id, QuestList) of
                #quest{finish = ?quest_status_reward} ->
                    {false, ?T("任务已提交")};
                Q = #quest{finish = ?quest_status_true} ->
                    GL = format:val_to_gain(Items, holiday_war_order_quest),
                    case role_gain:do_notice(Role, GL) of
                        {false, #gain{msg = Msg}} ->
                            {false, Msg};
                        {ok, Role1} ->
                            NewQuest = Q#quest{finish = ?quest_status_reward},
                            NewQuestList = lists:keyreplace(Id, #quest.id, QuestList, NewQuest),
                            NRole = Role1#role{m_war_order = MWarOrder#m_war_order{quest_list = NewQuestList}},
                            push_quest(NRole, [NewQuest]),
                            log:log_gain(GL, Role, NRole, ?LS("运营活动_战令"), util:fbin("id:~w", [Id])),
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
reissue_award(Role = #role{m_war_order = #m_war_order{quest_list = []}}, _) ->  %% 若任务列表为空，则不存在补发
    {Role, []};
reissue_award(Role = #role{m_war_order = MWarOrder = #m_war_order{period = Period, period_day = PeriodDay, quest_list = QuestList}}, 0) -> %% 同周期跨天补发
    ExpItemId = holiday_war_order_data:get_exp_item(Period),
    Now = date:unixtime(),
    {RestQuestList, OverdueQL} = lists:partition(fun(#quest{end_time = EndTime}) -> EndTime > Now end, QuestList),
    GrowFun = fun(#quest{id = QuestId, finish = ?quest_status_true}, {AccMailItem, AccExpItem}) ->
            AwardList = holiday_war_order_data:get_reward(QuestId),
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
                PeriodName = holiday_war_order_data:period_name(Period),
                {ok, RoleT} = mail:add(Role, {util:fbin("~ts奖励补发", [PeriodName]), util:fbin("亲爱的冒险者大人, 以下是您~ts活动中未领取的奖励，请查收", [PeriodName]), Assets, Items, ?T("战令活动"), ?day_s + date:unixtime()}),
                RoleT;
            _ ->
                Role
        end,
    Gain = format:val_to_gain(ExpItem, holiday_war_order),
    NewRole = case role_gain:do(NRole, Gain) of
                  {false, _} ->
                      ?ERR("【~w】无法领取战令补发奖励~w", [Role#role.name, ExpItem]),
                      NRole;
                  {ok, NRoleT} ->
                      log:log_gain(Gain, Role, NRoleT, ?LS("运营活动_战令"), util:fbin("领取跨日补发奖励 ~w ~w", [Period, PeriodDay])),
                      NRoleT
              end,
    {NewRole#role{m_war_order = MWarOrder#m_war_order{quest_list = RestQuestList, exp_status = ?false}}, OverdueQL};
reissue_award(Role = #role{m_war_order = MWarOrder = #m_war_order{period = Period, period_day = PeriodDay, quest_list = QuestList, lev_reward = LevReward, rmb_status = RmbStatus}}, 1) -> %% 不同周期补发
    ExpItemId = holiday_war_order_data:get_exp_item(Period),
    GrowFun = fun(#quest{id = QuestId, finish = ?quest_status_true}, {AccMailItem, AccExpItem}) ->
            AwardList = holiday_war_order_data:get_reward(QuestId),
            {ExpAward, MailAward} = lists:partition(fun({ItemId, _}) -> ItemId =:= ExpItemId end, AwardList),
            NewAccItem = item_lib:merge(MailAward, AccMailItem),
            NewExpItem = item_lib:merge(ExpAward, AccExpItem),
            {NewAccItem, NewExpItem};
        (_, DataT) ->
            DataT
    end,
    {MailItem, ExpItem} = lists:foldl(GrowFun, {[], []}, QuestList),
    Gain = format:val_to_gain(ExpItem, holiday_war_order),
    NRole = case role_gain:do(Role, Gain) of  %% 先领取经验道具，后根据最新经验领取等级奖励
                {false, _} ->
                    ?ERR("【~w】无法领取战令补发奖励~w", [Role#role.name, ExpItem]),
                    Role;
                {ok, NRoleT} ->
                    log:log_gain(Gain, Role, NRoleT, ?LS("运营活动_战令"), util:fbin("领取战令补发经验奖励 ~w ~w", [Period, PeriodDay])),
                    NRoleT
            end,
    {NewLev, _} = calc_lev(NRole),
    CanGetLevReward = [LevCfg || LevCfg <- holiday_war_order_data:lev_reward_list(Period), NewLev >= LevCfg],
    Fun = fun(LevT, {AllRewardT, LevRewardT}) ->
        RewardT = holiday_war_order_data:get_lev_reward({Period, LevT}),
        RmbRewardT = holiday_war_order_data:get_rmb_lev_reward({Period, LevT}),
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
    NewRole0 =
        case NewMailItem of
            [_ | _] ->
                {Assets, Items} = format:split_assets_items(NewMailItem),
                PeriodName = holiday_war_order_data:period_name(Period),
                {ok, RoleT} = mail:add(NRole, {util:fbin("~ts奖励补发", [PeriodName]), util:fbin("亲爱的冒险者大人, 以下是您~ts活动中未领取的奖励，请查收", [PeriodName]), Assets, Items, ?T("战令活动"), ?day_s + date:unixtime()}),
                RoleT;
            _ ->
                NRole
        end,
    NewRole = del_holiday_assets(NewRole0, ExpItemId),
    {NewRole#role{m_war_order = MWarOrder#m_war_order{quest_list = [], lev_reward = [], rmb_status = ?false, card = [], exp_num = 0, exp_status = ?false}}, QuestList}.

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
check_new_quest(Role = #role{m_war_order = #m_war_order{period = Period, period_day = PeriodDay}}, StartTime) ->
    WeekQuestList = [W || W = #war_order_data{min_day = MinDay, max_day = MaxDay} <- holiday_war_order_data:week_quest_list(Period), PeriodDay >= MinDay, PeriodDay =< MaxDay],
    case holiday_war_order_data:day_quest_list({Period, PeriodDay}) ++ holiday_war_order_data:period_quest_list(Period) ++ WeekQuestList of
        QuestL = [_ | _] ->
            do_check_new_quest(QuestL, StartTime, Role);
        _ ->
            Role
    end.
do_check_new_quest([], _, Role) ->
    Role;
do_check_new_quest([#war_order_data{quest_type = QuestType, day = Day, max_day = WeekMaxDay, goal_id = Id, progress = Progress} | T], StartTime, Role = #role{m_war_order = MWarOrder = #m_war_order{end_time = EndTime, quest_list = QuestList}}) ->
%%    case Id == 44036 of
%%        true ->
%%            OpenTime = sys_env:get(open_timestamp),
%%            case OpenTime < 1576166400 of
%%                true ->
%%                    case lists:keymember(Id, #quest.id, QuestList) of
%%                        true ->
%%                            do_check_new_quest(T, StartTime, Role);
%%                        _ ->
%%                            Progress1 = quest_prog_init:do(Role, Progress, Id),
%%                            Finish = case [false || #quest_progress{finish = ?false} <- Progress1] of
%%                                         [] -> ?true;
%%                                         _ -> ?false
%%                                     end,
%%                            QuestEndTimeT = if
%%                                                QuestType == ?quest_war_order_daily-> StartTime + ?day_s(Day) - 1;
%%                                                QuestType == ?quest_war_order_week -> StartTime + ?day_s(WeekMaxDay) - 1;
%%                                                true -> EndTime
%%                                            end,
%%                            QuestEndTime = min(QuestEndTimeT, EndTime),
%%                            {NewProgress, Role1} = quest:load_progress(Progress1, holiday_war_order, Id, [], Role),
%%                            NewQuest = #quest{id = Id, finish = Finish, progress = NewProgress, type = QuestType, end_time = QuestEndTime},
%%                            NewQuestList = [NewQuest | QuestList],
%%                            NRole = Role1#role{m_war_order = MWarOrder#m_war_order{quest_list = NewQuestList}},
%%                            do_check_new_quest(T, StartTime, NRole)
%%                    end;
%%                _ ->
%%                    do_check_new_quest(T, StartTime, Role)
%%            end;
%%        _ ->
%%            do_check_new_quest(T, StartTime, Role)
%%    end,
    OpenTime = sys_env:get(open_timestamp),
    case lists:keymember(Id, #quest.id, QuestList) of
        true ->
            do_check_new_quest(T, StartTime, Role);
        _ when Id == 44036 andalso OpenTime >= 1576166400 ->
            do_check_new_quest(T, StartTime, Role);
        _ ->
            Progress1 = quest_prog_init:do(Role, Progress, Id),
            Finish = case [false || #quest_progress{finish = ?false} <- Progress1] of
                         [] -> ?true;
                         _ -> ?false
                     end,
            QuestEndTimeT = if
                               QuestType == ?quest_war_order_daily-> StartTime + ?day_s(Day) - 1;
                               QuestType == ?quest_war_order_week -> StartTime + ?day_s(WeekMaxDay) - 1;
                               true -> EndTime
                           end,
            QuestEndTime = min(QuestEndTimeT, EndTime),
            {NewProgress, Role1} = quest:load_progress(Progress1, holiday_war_order, Id, [], Role),
            NewQuest = #quest{id = Id, finish = Finish, progress = NewProgress, type = QuestType, end_time = QuestEndTime},
            NewQuestList = [NewQuest | QuestList],
            NRole = Role1#role{m_war_order = MWarOrder#m_war_order{quest_list = NewQuestList}},
            do_check_new_quest(T, StartTime, NRole)
    end.

%% 计算当前等级和经验
calc_lev(#role{holiday_assets = HolidayAssets, m_war_order = #m_war_order{period = Period}}) ->
    ItemId = holiday_war_order_data:get_exp_item(Period),
    case lists:keyfind(ItemId, 1, HolidayAssets) of
        {_, Exp} ->
            Lev = case holiday_war_order_data:get_lev({Period, Exp}) of
                      LevT when is_integer(LevT) -> LevT;
                      _ -> 0
                  end,
            {Lev, Exp};
        _ ->
            Lev = case holiday_war_order_data:get_lev({Period, 0}) of
                      LevT when is_integer(LevT) -> LevT;
                      _ -> 0
                  end,
            {Lev, 0}
    end.

%% 设置图标
set_activity_status(Period, Status, Args) ->
    case holiday_war_order_data:get_icon(Period) of
        Icon when is_integer(Icon) ->
            activity_self:set_activity(Icon, Status, Args);
        _ -> skip
    end.

%% 计算活动开启天数
calc_day(Role) ->
    Now = date:unixtime(),
    OpenTime = holiday_war_order_data:period_list(),
    case is_open_time(OpenTime, Now, Role) of
        {true, Period, StartTime, EndTime} ->
            PeriodDay = date:day_diff(StartTime, Now) + 1,
            {Period, PeriodDay, StartTime, EndTime};
        _ ->
            {0, 0, 0, 0}
    end.

%% 判断是否为开启时间
is_open_time([], _Now, _Role) ->
    false;
is_open_time([{Period, StartTime, EndTime} | Other], Now, Role) ->
    Time1 = holiday_role:parse_time(StartTime, Role),
    Time2 = holiday_role:parse_time(EndTime, Role),
    case Now >= Time1 andalso Now =< Time2  of
        true -> {true, Period, Time1, Time2};
        _ ->
            is_open_time(Other, Now, Role)
    end.

%% 检查这个充值ID对应的礼包是否可购买,true为可以购买
-spec is_charge_war_order(#role{}, pos_integer()) -> boolean().
is_charge_war_order(Role = #role{m_war_order = #m_war_order{period = Period, card = CardL}}, ChargeId) ->
    case holiday_war_order_data:charge({Period, ChargeId}) of
        CardId when is_integer(CardId) ->
            case calc_day(Role) of
                {Period, _, _, _} -> %% 当前仍在活动
                    case lists:keyfind(CardId, 1, CardL) of
                        false -> true;
                        _ -> false
                    end;
                _ -> false
            end;
        _ -> true
    end.