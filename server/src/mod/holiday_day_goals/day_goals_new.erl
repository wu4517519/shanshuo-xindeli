%%----------------------------------------------------
%% 新七日目标
%%
%% @author 
%%----------------------------------------------------
-module(day_goals_new).
-export([
    compensate/1
    ,bug_login/1
    ,login/1
    ,zero_flush/1
    ,reissue_award/2
    ,set_activity_status/3
    ,push_quest/1
    ,push_lev_reward/1
    ,push_change_lev/2
    ,take_lev_reward/2
    ,update_quest/3
    ,commit_quest/2
    ,get_quest/1
    ,del_quest/2

    ,do_2020_04_04/1
]).
-export([
    gm_update_quest_2019_12_19/0
    ,gm_update_quest_2019_12_19/1
    ,gm_update_quest/1
    ,gm_finish_quest/1
]).
-include("common.hrl").
-include("role.hrl").
-include("quest.hrl").
-include("day_goals.hrl").
-include("gain.hrl").
-include("log.hrl").
-include("activity.hrl").
-include("var.hrl").
-include("trigger.hrl").

%% @doc 补偿任务进度次数
gm_update_quest_2019_12_19() ->
    role_group:apply(world, {?MODULE, gm_update_quest_2019_12_19, []}),
    ok.
gm_update_quest_2019_12_19(Role) ->
    case date:unixtime() >= (1576771199+1) of
        true ->
            {ok, Role};
        _ ->
            case var:get_var(Role, other, ?var_other_quest_7004_2019_12_19, ?false) of
                ?false ->
                    {ok, Role1} = bug_login(Role),
                    {ok, Role2} = day_goals:do_ref_quest(Role1),
                    {ok, Role3} = holiday_war_order:gm_login(Role2),
                    NewRole = role_trigger:fire(#evt_enter_secret_kill_monster2{count = 5}, Role3),
                    NewRole2 = var:set_var(NewRole, other, ?var_other_quest_7004_2019_12_19, ?true),
                    ?INFO("玩家~w修复了七日目标、战令任务，并且补偿了次数", [Role#role.id]),
                    {ok, NewRole2};
                _ ->
                    {ok, Role}
            end
    end.

%% @doc gm处理
gm_update_quest(all) ->
    role_group:apply(world, {?MODULE, gm_update_quest, []});
gm_update_quest(Role = #role{m_day_goals = #m_day_goals{period = Period, grow_list = GrowList}}) when GrowList =/= [] andalso (Period == 2 orelse Period == 3) ->
    {ok, Role1} = day_goals:do_ref_quest2(Role),
    {ok, Role2} = bug_login(Role1),
    set_activity_status(Period, ?activity_status_start, []),
    ?INFO("玩家~w处理了七日目标新旧版本混乱的问题, 周期:~w", [Role#role.id, Period]),
    NewRole = var:set_var(Role2, other, ?var_other_day_goals_quest, ?true),
    {ok, NewRole};
gm_update_quest(Role) ->
    {ok, Role}.

%% 登陆处理
-spec bug_login(#role{}) -> {ok, #role{}}.
bug_login(all) ->
    role_group:apply(world, {?MODULE, bug_login, []}),
    ok;
bug_login(Role = #role{m_day_goals = #m_day_goals{new_grow_list = []}}) ->
    {ok, Role};
bug_login(Role = #role{m_day_goals = #m_day_goals{new_grow_list = QuestList}}) ->
    Role1 = del_quest(QuestList, Role),
    QuestList1 = quest_revise:do_list(Role1, day_goals_new, QuestList),
    {NewQuestList, Role2 = #role{m_day_goals = MDayGoals}} = quest:load_quest(QuestList1, [], day_goals_new, Role1),
    NRole = Role2#role{m_day_goals = MDayGoals#m_day_goals{new_grow_list = NewQuestList}},
    NRole2 = check_new_quest(NRole),
    {ok, NRole2}.

%% 补偿中途开启造成的损失
-spec compensate(#role{}) -> {ok, #role{}}.
compensate(all) ->
    role_group:apply(world, {?MODULE, compensate, []}),
    ok;
compensate(Role = #role{reg_time = RegTime, m_day_goals = #m_day_goals{period = Period}}) ->
    IsCompensate = var:get_var(Role, other, ?var_other_is_compensate_day_goals, 2),
    Now = date:unixtime(),
    case IsCompensate =/= 3 of
        true ->
            case Now < 1555603200 of
                true ->
                    Day = date:day_diff(RegTime, Now) + 1,
                    if
                        Period =:= 13 ->
                            ExpItem = day_goals_new_data:get_exp_item(Period),
                            Num = max(0, (Day - 84) * 50 - 20),
                            {ok, RoleT} = mail:add(Role, {?T("进度补回"), ?T("亲爱的冒险者大人，这是您的魔盒秘密活动进度补回道具，请查收确认."), [], [{ExpItem, Num}], ?T("新七日目标补进度"), ?day_s + Now}),
                            NRole = var:set_var(RoleT, other, ?var_other_is_compensate_day_goals, 3),
                            {ok, NRole};
                        true ->
                            {ok, var:set_var(Role, other, ?var_other_is_compensate_day_goals, 3)}
                    end;
                _ ->
                    {ok, var:set_var(Role, other, ?var_other_is_compensate_day_goals, 3)}
            end;
        _ ->
            {ok, Role}
    end.

%% @doc 推送任务信息
-spec gm_finish_quest(#role{}) -> {ok, #role{}}.
gm_finish_quest(all) ->
    role_group:apply(world, {?MODULE, gm_finish_quest, []}),
    ok;
gm_finish_quest(Role = #role{m_day_goals = M = #m_day_goals{new_grow_list = QuestList, period = Period, period_day = PeriodDay}}) when Period == 2 orelse Period == 3 ->
    case date:unixtime() > 1576857599 of
        true ->
            {ok, Role};
        _ ->
            Fun = fun(Q = #quest{finish = IsFinish,id = GrowId, progress = Progress}, Acc) ->
                case IsFinish of
                    ?quest_status_reward -> [Q | Acc];
                    _ ->
                        NewQ =
                        case day_goals_new_data:get_quest(GrowId) of
                            #grow_data{day = PeriodDay} ->  %% 期数一样的
                                NewProgress = [Tmp#quest_progress{finish = ?true, value = Target} || Tmp = #quest_progress{target_val = Target} <- Progress],
                                Q#quest{finish = ?quest_status_true, progress = NewProgress};
                            _ -> %% 累充任务
                                Q
                        end,
                        [NewQ | Acc]
                end
            end,
            NewQuestList = lists:foldl(Fun, [], QuestList),
            NewM = M#m_day_goals{new_grow_list = NewQuestList},
            ?INFO("~w执行了任务修正", [Role#role.id]),
            {ok, Role#role{m_day_goals = NewM}}
    end;
gm_finish_quest(Role) ->
    {ok, Role}.

get_period_name(2) -> ?T("冒险日记");
get_period_name(3) -> ?T("魔盒秘密");
get_period_name(5) -> ?T("冒险日记");
get_period_name(6) -> ?T("魔盒秘密");
get_period_name(8) -> ?T("冒险日记");
get_period_name(9) -> ?T("魔盒秘密");
get_period_name(10) -> ?T("冒险日记");
get_period_name(11) -> ?T("魔盒秘密");
get_period_name(12) -> ?T("冒险日记");
get_period_name(13) -> ?T("魔盒秘密");
get_period_name(_) -> ?T("新七日目标").
do_award_2020_4_4(Role = #role{m_day_goals = MDayGoals = #m_day_goals{period = Period, lev_reward = LevReward}}, 7) ->
    LevRewardCfg = [LevId  || LevId <- day_goals_new_data:lev_reward_list(Period)],
    CanGetLevReward = LevRewardCfg -- LevReward,
    GetLevReward =  lists:flatten([day_goals_new_data:get_lev_reward({Period, LevId}) || LevId <- CanGetLevReward]),
    NewMailItem = item_lib:merge(GetLevReward, []),
    NRole1 =
    case NewMailItem of
        [_|_] ->
            ?INFO("[~ts] 七日目标数据福利任务补发邮件内容为:~w, 当前已领取的奖励id为:~w", [Role#role.name, NewMailItem, LevReward]),
            {Assets, Items} = format:split_assets_items(NewMailItem),
            PeriodName = get_period_name(Period),
            Msg = util:fbin(?T("尊敬的玩家：\n      您好，为表达对全国各族人民抗击新冠肺炎疫情斗争牺牲烈士和逝世同胞的深切哀悼，响应国务院全国停止公共娱乐活动号召，游戏已于4月4日暂停服务一日，因您的角色在4月4日处于（~ts）活动期最后一天，现为您补发由于暂停服务而无法完成的进度奖励，请查收，祝游戏愉快。"), [PeriodName]),
            {ok, RoleT} = mail:add(Role, {?T("活动补发邮件"), Msg, Assets, Items, ?T("活动补发邮件"), ?day_s + date:unixtime()}),
            RoleT#role{m_day_goals = MDayGoals#m_day_goals{lev_reward = LevRewardCfg}};
        _ ->
            ?INFO("[~ts] 七日目标数据没有需要补发的奖励:~w, 当前已领取的奖励id为:~w", [Role#role.name, NewMailItem, LevReward]),
            Role
    end,
    var:set_var(NRole1, other, ?var_other_2020_4_4_flag, ?true);
do_award_2020_4_4(Role = #role{m_day_goals = #m_day_goals{period = Period}}, _) ->
    L = [{2,[{80212,75}]} ,{3,[{80214,60}]} ,{5,[{80213,75}]} ,{6,[{80215,60}]} ,{8,[{80216,75}]} ,{9,[{80217,60}]} ,{10,[{80218,75}]} ,{11,[{80219,60}]} ,{12,[{80220,75}]} ,{13,[{80222,60}]}],
    case lists:keyfind(Period, 1, L) of
        {_, MailItem} ->
            ?INFO("[~ts] 七日目标数据福利任务补发邮件内容为:~w", [Role#role.name, MailItem]),
            {Assets, Items} = format:split_assets_items(MailItem),
            PeriodName = get_period_name(Period),
            Msg = util:fbin(?T("尊敬的玩家：\n      您好，为表达对全国各族人民抗击新冠肺炎疫情斗争牺牲烈士和逝世同胞的深切哀悼，响应国务院全国停止公共娱乐活动号召，游戏已于4月4日暂停服务一日，因您的角色在4月4日处于(~ts)活动期内，现为您补发一天的任务进度值道具，请查收，祝游戏愉快"), [PeriodName]),
            {ok, RoleT} = mail:add(Role, {?T("活动补发邮件"), Msg, Assets, Items, ?T("活动补发邮件"), ?day_s + date:unixtime()}),
            var:set_var(RoleT, other, ?var_other_2020_4_4_flag, ?true);
        _ ->
            ?ERR("20200404停服七日目标补发失败,~w", [Period]),
            var:set_var(Role, other, ?var_other_2020_4_4_flag, ?true)
    end.

do_2020_04_04(Role = #role{reg_time = RegTime, m_day_goals = #m_day_goals{period = Period}}) ->
    Now = date:unixtime(),
    IsDd20200404 = var:get_var(Role, other, ?var_other_2020_4_4_flag, ?false),
    case Now >= 1586016000 andalso Now < 1586102400 andalso (IsDd20200404 == ?false) of
%%    case Now >= 1585986364 andalso Now < 1586102400 andalso (IsDd20200404 == ?false) of
        true ->
            RegDay = date:day_diff(RegTime, Now) + 1,
            RegDayList = [{2, 9,15}, {3, 16,22}, {5, 30,36}, {6, 37, 43}, {8, 51, 57}, {9, 58, 64}, {10, 65, 71}, {11, 72, 78}, {12, 79, 85}, {13, 86, 92}],
            case [{Min, Max} || {PeriodT, Min, Max} <- RegDayList, RegDay >= Min andalso RegDay =< Max andalso PeriodT == Period] of
                [{_, RegDay} | _] ->
                    ?INFO("[~ts] 七日目标补发为补发第7天，注册天数为:~w", [Role#role.name, RegDay]),
                    do_award_2020_4_4(Role, 7);
                [{_, _}|_] ->
                    ?INFO("[~ts] 七日目标补发为补发1-6天的奖励，注册天数为:~w", [Role#role.name, RegDay]),
                    do_award_2020_4_4(Role, 6);
                _ ->
                    ?INFO("[~ts] 注册天数不对，没有进行补发，注册天数为:~w, 旧周期数据为:~w", [Role#role.name, RegDay, Period]),
                    var:set_var(Role, other, ?var_other_2020_4_4_flag, ?true)
            end;
        _ -> Role
    end.

%% 登陆处理
-spec login(#role{}) -> {ok, #role{}}.
login(Role = #role{reg_time = RegTime, m_day_goals = #m_day_goals{new_grow_list = QuestList, grow_list = OldVersionGrowList, period = OldPeriod, period_day = OldPeriodDay}}) ->
    Date = date:unixtime(),

    {Period, PeriodDay} = get_period(RegTime),
    EndTime = get_end_time(RegTime, Period),
    ?DEBUG("七日目标登陆 ~w ~w ", [OldPeriod, OldPeriodDay]),
    if
        OldVersionGrowList =/= [] ->
            %% 若老版本还在进行中，则不开新版
            {ok, Role};
        OldPeriod > Period ->
            %% 期数大于当前期数 代表活动已结算
            {ok, Role};
        OldPeriod =/= Period ->
            case Date >= EndTime of
                true ->  %% 若重新登陆时，期数跨期过了最后一期
                    {NRole = #role{m_day_goals = MDayGoals} , _} = reissue_award(Role, 1),
                    {ok, NRole#role{m_day_goals = MDayGoals#m_day_goals{period = Period+1, period_day = 0}}};
                _ ->
                    %% 期数小于当前期数 代表旧期数已结束，开启新期数活动
                    {NRole = #role{m_day_goals = MDayGoals}, _}= reissue_award(Role, 1),
                    NRole1 = NRole#role{m_day_goals = MDayGoals#m_day_goals{period = Period, period_day = PeriodDay, end_time = EndTime}},
                    NewRole0 = check_new_quest(NRole1),
                    {ok, NewRole} = compensate(NewRole0),
                    set_activity_status(Period, ?activity_status_start, []),
                    {ok, NewRole}
            end;
        Date >= EndTime ->  %% todo 这种情况要考虑优化一下
            {NRole = #role{m_day_goals = MDayGoals} , _} = reissue_award(Role, 1),
            {ok, NRole#role{m_day_goals = MDayGoals#m_day_goals{period = Period+1, period_day = 0}}};
        true -> %% 同一期内的
            case OldPeriodDay =:= PeriodDay of %% 同一天
                true ->
                    {ok, RefRole = #role{m_day_goals = #m_day_goals{new_grow_list = RefQuestList}}} = gm_finish_quest(Role),
                    QuestList1 = quest_revise:do_list(RefRole, day_goals_new, RefQuestList),
                    {NewQuestList, Role1 = #role{m_day_goals = MDayGoals}} = quest:load_quest(QuestList1, [], day_goals_new, RefRole),
                    NewRole0 = check_new_quest(Role1#role{m_day_goals = MDayGoals#m_day_goals{new_grow_list = NewQuestList, end_time = EndTime}}),
                    set_activity_status(Period, ?activity_status_start, []),
                    {ok, NewRole} = compensate(NewRole0),
                    {ok, NewRole};
                _ ->
                    {Role1 = #role{m_day_goals = #m_day_goals{new_grow_list = QuestList1}}, _} = reissue_award(Role, 0),
                    QuestList2 = quest_revise:do_list(Role, day_goals_new, QuestList1),
                    {NewQuestList, NRole = #role{m_day_goals = MDayGoals}} = quest:load_quest(QuestList2, [], day_goals_new, Role1),
                    NRole1 = NRole#role{m_day_goals = MDayGoals#m_day_goals{period_day = PeriodDay, end_time = EndTime, new_grow_list = NewQuestList}},
                    NewRole0 = check_new_quest(NRole1),
                    set_activity_status(Period, ?activity_status_start, []),
                    {ok, NewRole} = compensate(NewRole0),
                    {ok, NewRole}
            end
    end.

%% 登陆处理
zero_flush(Role = #role{reg_time = RegTime, m_day_goals = #m_day_goals{grow_list = OldVersionGrowList, period = OldPeriod, new_grow_list = OldGrowList}}) ->
    Date = date:unixtime(),

    {Period, PeriodDay} = get_period(RegTime),
    EndTime = get_end_time(RegTime, Period),
    ?DEBUG("新七日目标0点更新 ~w", [OldPeriod]),
    if
        OldVersionGrowList =/= [] ->
            %% 若老版本还在进行中，则不开新版
            {ok, Role};
        OldPeriod > Period ->
            %% 期数大于当前期数 代表活动已结算
            {ok, Role};
        OldPeriod =/= Period ->
            %% 期数小于当前期数 代表旧期数已结束，开启新期数活动
            {NRole, DelGrowList} = reissue_award(Role, 1),
            NRole2 = #role{m_day_goals = MDayGoals} = del_quest(DelGrowList, NRole),
            NRole3 = NRole2#role{m_day_goals = MDayGoals#m_day_goals{period = Period, period_day = PeriodDay, end_time = EndTime}},
            NewRole = check_new_quest(NRole3),
            set_activity_status(OldPeriod, ?activity_status_end, []),
            set_activity_status(Period, ?activity_status_start, []),
            {ok, NewRole};
        Date >= EndTime ->
            {NRole, _} = reissue_award(Role, 1),
            NRole2 = #role{m_day_goals = MDayGoals} = del_quest(OldGrowList, NRole),
            set_activity_status(OldPeriod, ?activity_status_end, []),
            {ok, NRole2#role{m_day_goals = MDayGoals#m_day_goals{period = Period+1, period_day = 0}}};
        true -> %% 同一期内的
            {NRole, DelGrowList} = reissue_award(Role, 0),
            NRole2 = #role{m_day_goals = MDayGoals} = del_quest(DelGrowList, NRole),
            NRole3 = NRole2#role{m_day_goals = MDayGoals#m_day_goals{period_day = PeriodDay, end_time = EndTime}},
            NewRole = check_new_quest(NRole3),
            set_activity_status(Period, ?activity_status_start, []),
            {ok, NewRole}
    end.

%% @doc 未领取奖励补发
reissue_award(Role = #role{m_day_goals = MDayGoals = #m_day_goals{period = Period, period_day = PeriodDay, old_data2 = OldData, new_grow_list = GrowList}}, 0) -> %% 同周期跨天补发
    ExpItemId = day_goals_new_data:get_exp_item(Period),
    {ChargeGrowL, CommGrowL} = lists:partition(fun(#quest{id = GrowId}) -> is_charge(GrowId) end, GrowList),
    GrowFun = fun(G = #quest{id = GrowId, finish = ?quest_status_true}, {AccMailItem, AccExpItem, NGrowList}) ->
            AwardList = day_goals_new_data:get_reward(GrowId),
            {ExpAward, MailAward} = lists:partition(fun({ItemId, _}) -> ItemId =:= ExpItemId end, AwardList),
            NewAccItem = item_lib:merge(MailAward, AccMailItem),
            NewExpItem = item_lib:merge(ExpAward, AccExpItem),
            NGrowListT = lists:keyreplace(GrowId, #quest.id, NGrowList, G#quest{finish = ?quest_status_reward}),
            {NewAccItem, NewExpItem, NGrowListT};
        (_, DataT) ->
            DataT
    end,
    {MailItem, ExpItem, NewCommGrowL} = lists:foldl(GrowFun, {[], [], CommGrowL}, CommGrowL),
    NRole =
        case MailItem of
            [_ | _] ->
                {Assets, Items} = format:split_assets_items(MailItem),
                PeriodName = day_goals_new_data:period_name(Period),
                {ok, RoleT} = mail:add(Role, {util:fbin("~ts奖励补发", [PeriodName]), util:fbin("亲爱的冒险者大人, ~ts活动中您有奖励未领取, 现为你奉上！", [PeriodName]), Assets, Items, ?T("新七日目标"), ?day_s + date:unixtime()}),
                RoleT;
            _ ->
                Role
        end,
    Gain = format:val_to_gain(ExpItem, day_goals_new),
    NewRole = case role_gain:do(NRole, Gain) of
                  {false, _} ->
                      ?ERR("【~w】无法领取七日目标补发奖励~w", [Role#role.name, ExpItem]),
                      NRole;
                  {ok, NRoleT} ->
                      log:log_gain(Gain, Role, NRoleT, ?LS("新七日目标"), util:fbin("领取七日目标补发奖励 ~w ~w", [Period, PeriodDay])),
                      NRoleT
              end,
    NewOldData = [{Period, PeriodDay, NewCommGrowL, MailItem, []} | OldData],
    {NewRole#role{m_day_goals = MDayGoals#m_day_goals{old_data2 = NewOldData, new_grow_list = ChargeGrowL}}, NewCommGrowL};
reissue_award(Role = #role{m_day_goals = #m_day_goals{new_grow_list = []}}, 1) ->  %% 若没有参加过活动，则不存在补发
    {Role, []};
reissue_award(Role = #role{m_day_goals = MDayGoals = #m_day_goals{period = Period, period_day = PeriodDay, old_data2 = OldData, new_grow_list = GrowList, lev_reward = LevReward}}, 1) -> %% 不同周期补发
    ExpItemId = day_goals_new_data:get_exp_item(Period),
    GrowFun = fun(G = #quest{id = GrowId, finish = ?quest_status_true}, {AccMailItem, AccExpItem, NGrowList}) ->
            AwardList = day_goals_new_data:get_reward(GrowId),
            {ExpAward, MailAward} = lists:partition(fun({ItemId, _}) -> ItemId =:= ExpItemId end, AwardList),
            NewAccItem = item_lib:merge(MailAward, AccMailItem),
            NewExpItem = item_lib:merge(ExpAward, AccExpItem),
            NGrowListT = lists:keyreplace(GrowId, #quest.id, NGrowList, G#quest{finish = ?quest_status_reward}),
            {NewAccItem, NewExpItem, NGrowListT};
        (_, DataT) ->
            DataT
    end,
    {MailItem, ExpItem, NewGrowList} = lists:foldl(GrowFun, {[], [], GrowList}, GrowList),
    Gain = format:val_to_gain(ExpItem, day_goals_new),
    NRole = case role_gain:do(Role, Gain) of  %% 先领取经验道具，后根据最新经验领取等级奖励
                  {false, _} ->
                      ?ERR("【~w】无法领取七日目标补发奖励~w", [Role#role.name, ExpItem]),
                      Role;
                  {ok, NRoleT} ->
                      log:log_gain(Gain, Role, NRoleT, ?LS("新七日目标"), util:fbin("领取七日目标补发奖励 ~w ~w", [Period, PeriodDay])),
                      NRoleT
              end,
    {NewLev, _} = calc_lev(NRole),
    LevRewardCfg = [LevId  || LevId <- day_goals_new_data:lev_reward_list(Period), NewLev >= LevId],
    CanGetLevReward = LevRewardCfg -- LevReward,
    GetLevReward =  lists:flatten([day_goals_new_data:get_lev_reward({Period, LevId}) || LevId <- CanGetLevReward]),
    NewMailItem = item_lib:merge(GetLevReward, MailItem),
    NewRole =
        case NewMailItem of
            [_ | _] ->
                {Assets, Items} = format:split_assets_items(NewMailItem),
                PeriodName = day_goals_new_data:period_name(Period),
                {ok, RoleT} = mail:add(NRole, {util:fbin("~ts奖励补发", [PeriodName]), util:fbin("亲爱的冒险者大人, ~ts活动中您有奖励未领取, 现为你奉上！", [PeriodName]), Assets, Items, ?T("新七日目标"), ?day_s + date:unixtime()}),
                RoleT;
            _ ->
                NRole
        end,
    NewOldData = [{Period, PeriodDay, NewGrowList, NewMailItem, LevReward ++ CanGetLevReward} | OldData],
    {NewRole#role{m_day_goals = MDayGoals#m_day_goals{old_data2 = NewOldData, new_grow_list = [], lev_reward = [], charge = 0, num = 0}}, GrowList}.

%% @doc 删除跨天任务触发器
-spec del_quest([#quest{}], #role{}) -> {[#quest{}], #role{}}.
del_quest([], Role) -> Role;
del_quest([#quest{progress = Progress}|Other], Role) ->
    Tids = [Tid || #quest_progress{finish = ?false, trigger = Tid} <- Progress, is_tuple(Tid)],
    NewRole = role_trigger:del(Tids, Role),
    del_quest(Other, NewRole).

%% @doc 任务进度更新
-spec update_quest(#role{}, #quest{}, #quest_progress{}) -> #role{}.
update_quest(Role = #role{m_day_goals = MDayGoals = #m_day_goals{new_grow_list = QuestList}}, Q = #quest{id = QuestId, progress = P}, Progress = #quest_progress{id = ProgressId}) ->
    NewP = lists:keyreplace(ProgressId, #quest_progress.id, P, Progress),
    case [false || #quest_progress{finish = ?false} <- NewP] of
        [] -> %% 所有进度完成 本成就可提交
            NewQuest = Q#quest{progress = NewP, finish = ?true},
            NewQuestList = lists:keyreplace(QuestId, #quest.id, QuestList, NewQuest),
            NewRole = Role#role{m_day_goals = MDayGoals#m_day_goals{new_grow_list = NewQuestList}},
            push_quest(NewRole, [NewQuest]),
            NewRole;
        _ -> %% 有进度没完成 还不能提交
            NewQuest = Q#quest{progress = NewP},
            NewQuestList = lists:keyreplace(QuestId, #quest.id, QuestList, NewQuest),
            push_quest(Role, [NewQuest]),
            Role#role{m_day_goals = MDayGoals#m_day_goals{new_grow_list = NewQuestList}}
    end.

%% @doc 推送任务信息
-spec push_quest(#role{}) -> ok.
push_quest(Role = #role{m_day_goals = #m_day_goals{new_grow_list = QuestList, period = Period, period_day = PeriodDay, end_time = EndTime}}) when Period == 2 orelse Period == 3 ->
    CliListT = [to_cli(I, PeriodDay) || I = #quest{} <- QuestList],
    CliList = [T || T <- CliListT, T =/= undefined],
    {Lev, Exp} = calc_lev(Role),
    sys_conn:pack_send(13604, {Period, PeriodDay, EndTime, Lev, Exp, CliList}),
    ok;
push_quest(Role = #role{m_day_goals = #m_day_goals{new_grow_list = QuestList, period = Period, period_day = PeriodDay, end_time = EndTime}}) ->
    CliList = [to_cli(I) || I = #quest{} <- QuestList],
    {Lev, Exp} = calc_lev(Role),
    sys_conn:pack_send(13604, {Period, PeriodDay, EndTime, Lev, Exp, CliList}),
    ok.

%% @doc 推送任务信息
-spec push_quest(#role{}, list()) -> ok.
push_quest(_Role = #role{m_day_goals = #m_day_goals{period_day = PeriodDay, period = Period}}, List) when Period == 2 orelse Period == 3 ->
    CliListT = [to_cli(I, PeriodDay) || I <- List],
    CliList = [T || T <- CliListT, T =/= undefined],
    sys_conn:pack_send(13605, {CliList}),
    ok;
push_quest(_Role, List) ->
    CliList = [to_cli(I) || I <- List],
    sys_conn:pack_send(13605, {CliList}),
    ok.
to_cli(#quest{id = Id, finish = Finish, progress = [#quest_progress{target_val = TarVal, value = Val}]}) ->
    {Id, Finish, TarVal, Val};
to_cli(#quest{id = Id, finish = Finish, progress = []}) ->
    {Id, Finish, 1, 1}.

to_cli(#quest{id = Id, finish = Finish, progress = [#quest_progress{target_val = TarVal, value = Val}]}, PeriodDay) ->
    case day_goals_new_data:get_quest(Id) of
        #grow_data{day = PeriodDay} ->  %% 期数一样的
            {Id, Finish, TarVal, Val};
        undefined -> %% 累充任务
            {Id, Finish, TarVal, Val};
        _ ->
            undefined
    end.

%% @doc 推送等级变化
-spec push_change_lev(#role{}, pos_integer()) -> ok.
push_change_lev(Role = #role{m_day_goals = #m_day_goals{period = Period}}, ItemId) ->
    NeedItemId = day_goals_new_data:get_exp_item(Period),
    case ItemId =:= NeedItemId of
        true ->
            {Lev, Exp} = calc_lev(Role),
            sys_conn:pack_send(13609, {Lev, Exp}),
            ok;
        _ ->
            ok
    end.

%% @doc 推送等级奖励
-spec push_lev_reward(#role{}) -> ok.
push_lev_reward(Role = #role{m_day_goals = #m_day_goals{lev_reward = LevReward}}) ->
    {Lev, _} = calc_lev(Role),
    sys_conn:pack_send(13607, {Lev, LevReward}),
    ok.

%% @doc 领取等级奖励
-spec take_lev_reward(#role{}, pos_integer()) -> {ok, #role{}} | {false, bitstring()}.
take_lev_reward(Role = #role{m_day_goals = MDayGoals = #m_day_goals{lev_reward = LevReward, period = Period}}, Id) ->
    {Lev, _} = calc_lev(Role),
    case Id > Lev of
        true ->
            {false, ?T("未达到领取等级")};
        _ ->
            case day_goals_new_data:get_lev_reward({Period, Id}) of
                Reward = [_ | _] ->
                    case lists:member(Id, LevReward) of
                        true ->
                            {false, ?T("奖励已领取")};
                        _ ->
                            GL = format:val_to_gain(Reward, day_goals_lev_reward),
                            case role_gain:do_notice(Role, GL) of
                                {false, #gain{msg = Msg}} ->
                                    {false, Msg};
                                {ok, NRole} ->
                                    NewRole = NRole#role{m_day_goals = MDayGoals#m_day_goals{lev_reward = [Id | LevReward]}},
                                    log:log_gain(GL, Role, NewRole, ?LS("新七日目标"), util:fbin("领取等级奖励 ~w", [Id])),
                                    push_lev_reward(NewRole),
                                    {ok, NewRole}
                            end
                    end;
                _ ->
                    {false, ?T("奖励不存在")}
            end
    end.

%% @doc 提交任务
-spec commit_quest(#role{}, Id::pos_integer()) -> {false, binary()} | {ok, #role{}}.
commit_quest(Role = #role{m_day_goals = MDayGoals = #m_day_goals{new_grow_list = QuestList}}, Id) ->
    case day_goals_new_data:get_reward(Id) of
        Items when is_list(Items) ->
            case lists:keyfind(Id, #quest.id, QuestList) of
                #quest{finish = ?quest_status_reward} ->
                    {false, ?T("任务已提交")};
                Q = #quest{finish = ?quest_status_true} ->
                    GL = format:val_to_gain(Items, day_goals_new_quest),
                    case role_gain:do_notice(Role, GL) of
                        {false, #gain{msg = Msg}} ->
                            {false, Msg};
                        {ok, Role1} ->
                            NewQuest = Q#quest{finish = ?quest_status_reward},
                            NewQuestList = lists:keyreplace(Id, #quest.id, QuestList, NewQuest),
                            NRole = Role1#role{m_day_goals = MDayGoals#m_day_goals{new_grow_list = NewQuestList}},
                            push_quest(NRole, [NewQuest]),
                            log:log_gain(GL, Role, NRole, ?LS("新七日目标任务"), util:fbin("id:~w", [Id])),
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

%% @doc 检查新任务
check_new_quest(Role = #role{m_day_goals = #m_day_goals{period = Period, period_day = PeriodDay}}) ->
    case day_goals_new_data:quest_list({Period, PeriodDay}) ++ day_goals_new_data:quest_list2(Period) of
        QusetL = [_ | _] ->
            do_check_new_quest(QusetL, Role);
        _ ->
            Role
    end.
do_check_new_quest([], Role) ->
    Role;
do_check_new_quest([#grow_data{goal_id = Id, progress = Progress} | T], Role = #role{m_day_goals = MDayGoals = #m_day_goals{new_grow_list = QuestList}}) ->
    case lists:keymember(Id, #quest.id, QuestList) of
        true ->
            do_check_new_quest(T, Role);
        _ ->
            Progress1 = quest_prog_init:do(Role, Progress, Id),
            Finish = case [false || #quest_progress{finish = ?false} <- Progress1] of
                         [] -> ?true;
                         _ -> ?false
                     end,
            {NewProgress, Role1} = quest:load_progress(Progress1, day_goals_new, Id, [], Role),
            NewQuest = #quest{id = Id, finish = Finish, progress = NewProgress},
            NewQuestList = [NewQuest | QuestList],
            NRole = Role1#role{m_day_goals = MDayGoals#m_day_goals{new_grow_list = NewQuestList}},
            do_check_new_quest(T, NRole)
    end.

%% 获取活动第几期
get_period(RegTime) ->
    Date = date:unixtime(),
    Day = date:day_diff(RegTime, Date),
    Period = min((Day) div 7 + 1, day_goals_new_data:get_max()),
    {Period, Day rem 7 + 1}.

%% 计算当前等级和经验
calc_lev(#role{holiday_assets = HolidayAssets, m_day_goals = #m_day_goals{period = Period}}) ->
    ItemId = day_goals_new_data:get_exp_item(Period),
    case lists:keyfind(ItemId, 1, HolidayAssets) of
        {_, Exp} ->
            Lev = case day_goals_new_data:get_lev({Period, Exp}) of
                      LevT when is_integer(LevT) -> LevT;
                      _ -> 0
                  end,
            {Lev, Exp};
        _ ->
            Lev = case day_goals_new_data:get_lev({Period, 0}) of
                      LevT when is_integer(LevT) -> LevT;
                      _ -> 0
                  end,
            {Lev, 0}
    end.

%% 当配置更改的时候，重置结束时间
get_end_time(RegTime, Period) ->
    {_, Time} = date:seconds_to_datetime(RegTime),
    N = (day_goals_data:get_const(over_time)) * Period - 1,
    DiffTime = N * 86400 + calendar:time_to_seconds({23, 59, 59}) - calendar:time_to_seconds(Time),
    ?DEBUG("七日目标:~w", [N]),
    RegTime+DiffTime.

%% 设置图标
set_activity_status(Period, Status, Args) ->
    case day_goals_new_data:get_icon(Period) of
        Icon when is_integer(Icon) ->
            activity_self:set_activity(Icon, Status, Args);
        _ -> skip
    end.


%% 判断是否为累充任务
is_charge(QuestId) ->
    case day_goals_new_data:get_quest(QuestId) of
        #grow_data{} -> false;
        _ -> true
    end.

%% 获取任务类型
-spec get_quest(pos_integer()) -> #grow_data{}.
get_quest(Id) ->
    case day_goals_new_data:get_quest(Id) of
        GrowData = #grow_data{} -> GrowData;
        _ -> day_goals_new_data:get_quest2(Id)
    end.