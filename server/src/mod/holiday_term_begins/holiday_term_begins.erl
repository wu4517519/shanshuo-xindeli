%%----------------------------------------------------
%% 开学副本
%%
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------
-module(holiday_term_begins).
-export([
    init/0
    ,login/1
    ,zero_flush/1
    ,do_bug/0
    ,do_bug/1
    ,push/1
    ,push_base/1
    ,buy_fight_count/1
    ,combat/1
    ,combat_over/4
    ,commit_paper/2
    ,paper_rate/1
    ,get_paper_award/2
    ,do_get_paper_count_per/0
]).
-include("common.hrl").
-include("role.hrl").
-include("holiday.hrl").
-include("holiday_term_begins.hrl").
-include("gain.hrl").
-include("formation.hrl").
-include("combat.hrl").
-include("unit.hrl").
-include("log.hrl").
-include("trigger.hrl").
-include("assets.hrl").
-include("var.hrl").


%% @doc 初始化
-spec init() -> #m_holiday_term_begins{}.
init() -> #m_holiday_term_begins{}.

-spec login(#role{}) -> {ok, #role{}}.
login(Role = #role{m_holiday_term_begins = #m_holiday_term_begins{camp_id = CampId, round = OldRound}}) ->
    Now = date:unixtime(),
    OpenTime = holiday_term_begins_data:round_list(),
    {Round, RoundStartTime, RoundEndTime} = case is_open_time(OpenTime, Now, Role) of
                                                {true, RoundT, StartTimeT, EndTimeT} ->
                                                    {RoundT, StartTimeT, EndTimeT};
                                                _ ->
                                                    {0, 0, 0}
                                            end,
    NewRole = case holiday_lib:get_open_holiday(Role, [?hd_7008_func_term_begins, ?hd_97008_func_term_begins, ?hd_997008_func_term_begins]) of
                  #holiday{camp_id = CampId} ->
                      case OldRound =/= Round of
                          true ->  %% 需要进行轮次更替
                              %% 初始化角色数据
                              NRole = #role{m_holiday_term_begins = MHolidayTermsBegins1 = #m_holiday_term_begins{}} = mail_order_reward(Role),
                              OrderEndTime = RoundStartTime + ?day_s(5),
                              FightCount = holiday_term_begins_data:get_const(free_fight_count),
                              BossEndTime = RoundEndTime - 30*60,
                              NRole1 = NRole#role{m_holiday_term_begins = MHolidayTermsBegins1#m_holiday_term_begins{round = Round,
                                  round_endtime = RoundEndTime, difficulty = 1, order_id = 1, order_endtime = OrderEndTime,
                                  fight_count = FightCount, buy_count = 0, order_hp = [], submit_paper = 0, paper_reward = [],
                                  boss_endtime = BossEndTime, boss_dps = 0, boss_dps_list = [], all_boss_dps = 0,
                                  best_partner_id = 0, hurt_statistics = []}},
                              NRole1;
                          _ ->
                              Role
                      end;
                  #holiday{camp_id = NewCampId} ->    %% 新一期活动
                      %% 初始化角色数据
                      NRole = #role{m_holiday_term_begins = MHolidayTermsBegins1 = #m_holiday_term_begins{}} = mail_order_reward(Role),
                      OrderEndTime = RoundStartTime + ?day_s(5),
                      FightCount = holiday_term_begins_data:get_const(free_fight_count),
                      BossEndTime = RoundEndTime - 30*60,
                      NRole1 = NRole#role{m_holiday_term_begins = MHolidayTermsBegins1#m_holiday_term_begins{camp_id = NewCampId, round = Round,
                          round_endtime = RoundEndTime, difficulty = 1, order_id = 1, order_endtime = OrderEndTime,
                          fight_count = FightCount, buy_count = 0, order_hp = [], submit_paper = 0, paper_reward = [],
                          boss_endtime = BossEndTime, boss_dps = 0, boss_dps_list = [], all_boss_dps = 0,
                          best_partner_id = 0, hurt_statistics = []}},
                      NRole1;
                  _ ->
                      NRole = mail_order_reward(Role),
                      NRole
              end,
    {ok, NewRole1} = do_bug(NewRole),
    {ok, NewRole1}.

%% @doc 处理七日目标登陆任务&充值任务 2019.1.31
do_bug() ->
    role_group:apply(world, {?MODULE, do_bug, []}).
do_bug(Role = #role{id = RoleId}) ->
    IsLoss = var:get_var(Role, other, ?var_other_holiday_term_begins_loss, 0),
    case IsLoss of
        1 ->
            {ok, Role};
        _ ->
            List = holiday_term_begins_boss_loss_data:list(),
            case lists:keyfind(RoleId, 1, List) of
                {_, ItemList = [_ | _]} ->
                    {NRole, AllLossList} = do_bug_loss(ItemList, Role, []),
                    Loss = format:val_to_loss(AllLossList, term_begins_bug_loss),
                    log:log_gain(Loss, Role, NRole, ?LS("开学副本补偿扣除"), util:fbin("扣除物品 ~w", [AllLossList])),
                    NRole1 = var:set_var(NRole, other, ?var_other_holiday_term_begins_loss, 1),
                    {Assets, Items} = format:split_assets_items([{3,100},{80234,1}]),
                    {ok, NewRole} = mail:add(NRole1, {?T("开学季副本结算奖励异常补偿"), ?T("亲爱的冒险者大人：\n在9月11日的开学季副本活动中，由于在结算时服务器出现网络波动，导致了您获得的结算奖励数据出现异常。经过小助手的紧急处理，现已将奖励数据修复正常。\n在此，小助手给冒险者大人您说一声对不起！并附上一份小心意，还请查收！\n感谢大人您的理解与支持，冒险世界因为有您而更好！\n"), Assets, Items, ?T("开学副本活动补偿"), ?day_s(3) + date:unixtime()}),
                    {ok, NewRole};
                _ ->
                    NRole = var:set_var(Role, other, ?var_other_holiday_term_begins_loss, 1),
                    {ok, NRole}
            end
    end.

do_bug_loss([], Role, AllLossList) ->
    {Role, AllLossList};
do_bug_loss([LossCfg = {ItemId, Num} | Other], Role = #role{assets = #assets{gold = Gold, feather_exchange = FeatherExchange}}, AllLossList) ->
    Loss = format:val_to_loss([LossCfg], term_begins_bug_loss),
    case role_gain:do(Role, Loss, #gain_loss_opts{need_notify_fail_item = no}) of
        {ok, Role1, _} ->
            NewAllLossList = [LossCfg | AllLossList],
            do_bug_loss(Other, Role1, NewAllLossList);
        _ ->
            LossCfg2 = case ItemId of
                            ?assets_gold ->  [{?assets_gold, min(Num, Gold)}];
                            ?assets_feather_exchange -> [{?assets_feather_exchange, min(Num, FeatherExchange)}];
                            _ -> []
            end,
            Loss2 = format:val_to_loss(LossCfg2, term_begins_bug_loss),
            case role_gain:do(Role, Loss2, #gain_loss_opts{need_notify_fail_item = no}) of
                {ok, Role2, _} ->
                    NewAllLossList = LossCfg2 ++ AllLossList,
                    do_bug_loss(Other, Role2, NewAllLossList);
                _ ->
                    ?ERR("~ts在开学季副本BOSS补偿扣除~w时仍然失败~w", [Role#role.name, LossCfg, LossCfg2]),
                    do_bug_loss(Other, Role, AllLossList)
            end
    end.

-spec zero_flush(#role{}) -> {ok, #role{}}.
zero_flush(Role = #role{m_holiday_term_begins = MHolidayTermsBegins = #m_holiday_term_begins{camp_id = CampId, round = OldRound}}) ->
    
    Now = date:unixtime(),
    OpenTime = holiday_term_begins_data:round_list(),
    {Round, RoundStartTime, RoundEndTime} = case is_open_time(OpenTime, Now, Role) of
                                       {true, RoundT, StartTimeT, EndTimeT} ->
                                           {RoundT, StartTimeT, EndTimeT};
                                       _ ->
                                           {0, 0, 0}
                                   end,
    NewRole = case holiday_lib:get_open_holiday(Role, [?hd_7008_func_term_begins, ?hd_97008_func_term_begins, ?hd_997008_func_term_begins]) of
                #holiday{camp_id = CampId} ->
                    case OldRound =/= Round of
                        true ->  %% 需要进行轮次更替
                            %% 初始化角色数据
                            NRole = #role{m_holiday_term_begins = MHolidayTermsBegins1 = #m_holiday_term_begins{}} = mail_order_reward(Role),
                            OrderEndTime = RoundStartTime + ?day_s(5),
                            FightCount = holiday_term_begins_data:get_const(free_fight_count),
                            BossEndTime = RoundEndTime - 30*60,
                            NRole1 = NRole#role{m_holiday_term_begins = MHolidayTermsBegins1#m_holiday_term_begins{round = Round,
                                round_endtime = RoundEndTime, difficulty = 1, order_id = 1, order_endtime = OrderEndTime,
                                fight_count = FightCount, buy_count = 0, order_hp = [], submit_paper = 0, paper_reward = [],
                                boss_endtime = BossEndTime, boss_dps = 0, boss_dps_list = [], all_boss_dps = 0,
                                best_partner_id = 0, hurt_statistics = []}},
                            push(NRole1),
                            NRole1;
                        _ ->
                            NRole1 = Role#role{m_holiday_term_begins = MHolidayTermsBegins#m_holiday_term_begins{fight_count = holiday_term_begins_data:get_const(free_fight_count), buy_count = 0}},
                            push(NRole1),
                            NRole1
                    end;
                #holiday{camp_id = NewCampId} ->    %% 新一期活动
                    %% 初始化角色数据
                    NRole = #role{m_holiday_term_begins = MHolidayTermsBegins1 = #m_holiday_term_begins{}} = mail_order_reward(Role),
                    OrderEndTime = RoundStartTime + ?day_s(5),
                    FightCount = holiday_term_begins_data:get_const(free_fight_count),
                    BossEndTime = RoundEndTime - 30*60,
                    NRole1 = NRole#role{m_holiday_term_begins = MHolidayTermsBegins1#m_holiday_term_begins{camp_id = NewCampId, round = Round,
                        round_endtime = RoundEndTime, difficulty = 1, order_id = 1, order_endtime = OrderEndTime,
                        fight_count = FightCount, buy_count = 0, order_hp = [], submit_paper = 0, paper_reward = [],
                        boss_endtime = BossEndTime, boss_dps = 0, boss_dps_list = [], all_boss_dps = 0,
                        best_partner_id = 0, hurt_statistics = []}},
                    NRole1;
                _ ->
                    NRole = mail_order_reward(Role),
                    NRole
            end,
    {ok, NewRole}.

mail_order_reward(Role = #role{m_holiday_term_begins = MHolidayTermsBegins = #m_holiday_term_begins{paper_reward = OldPaperReward}}) ->
    Fun1 = fun({Id, Status}, Acc) ->
        case Status =:= ?holiday_term_begins_boss_reward_act of
            true ->
                Reward = holiday_term_begins_data:get_award(Id),
                Acc ++ Reward;
            _ ->
                Acc
        end
    end,
    Fun2 = fun({Id, _}, Acc) ->
        [{Id, ?holiday_term_begins_boss_reward_take} | Acc]
    end,
    RewardList = lists:foldl(Fun1, [], OldPaperReward),
    NewPaperReward = lists:foldl(Fun2, [], OldPaperReward),
    NewRole = case length(RewardList) =:= 0 of
        true ->
            Role;
        _ ->
            Role1 = Role#role{m_holiday_term_begins = MHolidayTermsBegins#m_holiday_term_begins{paper_reward = NewPaperReward}},
            {Assets, Items} = format:split_assets_items(RewardList),
            {ok, Role2} = mail:add(Role1, {util:fbin(?T("开学副本奖励补发"), []), color:msg(?T("冒险者大人：\n这是您在~ts中未领取的试卷收集奖励。请注意查收"), [{green, ?T("开学副本活动")}]), Assets, Items, ?LS("开学副本活动奖励自动发放"), ?day_s + date:unixtime()}),
            Role2
    end,
    NewRole.

%% 判断是否为开启时间
is_open_time([], _Now, _Role) ->
    false;
is_open_time([{Round, StartTime, EndTime} | Other], Now, Role) ->
    Time1 = holiday_role:parse_time(StartTime, Role),
    Time2 = holiday_role:parse_time(EndTime, Role),
    case Now >= Time1 andalso Now =< Time2  of
        true -> {true, Round, Time1, Time2};
        _ ->
            is_open_time(Other, Now, Role)
    end.

%% @doc 推送基础信息
-spec push(#role{}) -> ok.
push(#role{id = RoleId, m_holiday_term_begins = #m_holiday_term_begins{round = Round, order_endtime = OrderEndTime, difficulty = Difficulty,
    order_id = OrderId, fight_count = FightCount, buy_count = BuyCount, order_hp = OrderHp, boss_endtime = BossEndTime, boss_dps = BossDps}}) ->
    {BossId, BossHp, BuffLev} = case holiday_term_begins_mgr:get_boss(0) of
        #holiday_term_begins_boss{boss_id = BossId1, boss_hp = BossHp1, buff_lev = BuffLev1} ->
            {BossId1, BossHp1, BuffLev1};
        _ ->
            {0, [], 0}
    end,
    Now = date:unixtime(),
    BossFlag = util:if_true(Now >= OrderEndTime, ?true, ?false),
    BossTime = util:if_true(BossFlag =:= ?true, BossEndTime, OrderEndTime),
    {PaperNum, _} = get_paper_count_per(),
    ResFightCount = holiday_term_begins_data:get_const(limit_buy_count) - BuyCount,
    OrderHpPer = get_hp_per(OrderHp),
    BossHpPer = get_hp_per(BossHp),
    BuffDpsRank = holiday_term_begins_boss:cluster_roleid_rank_per(RoleId),
    sys_conn:pack_send(26700, {Round, BossEndTime, Difficulty, OrderId, FightCount, ResFightCount, OrderHpPer, BossFlag,
        PaperNum, BossId, BossTime, BossHpPer, BossDps, BuffLev, BuffDpsRank}),
    ok.

%% @doc 获取开学副本基础数据（第一个页面）
-spec push_base(#role{}) -> ok.
push_base(#role{id = RoleId, m_holiday_term_begins = #m_holiday_term_begins{round = Round, submit_paper = Count, order_id = OrderId}}) ->
    Rank = holiday_term_begins_boss:cluster_roleid_rank_per(RoleId),
    sys_conn:pack_send(26711, {Round, Rank, Count, OrderId -1}),
    ok.

%% 计算血量百分比
get_hp_per([]) -> 1000;
get_hp_per(BossHp) ->
    Fun = fun({_, Hp, HpMax}, {AllHp, AllHpMax}) ->
        {AllHp + Hp, AllHpMax + HpMax}
          end,
    {AllHpT, AllHpMaxT} = lists:foldl(Fun, {0, 0}, BossHp),
    case AllHpT > 0 of
        true -> max(10, util:floor(AllHpT / AllHpMaxT * 1000));  %% 只要血量大于0，最起码也得显示1%
        _ ->
            util:floor(AllHpT / AllHpMaxT * 1000)
    end.

%% @doc 购买挑战次数
-spec buy_fight_count(#role{}) -> {ok, #role{}, pos_integer(), pos_integer()} | {false, binary(), pos_integer(), pos_integer()}.
buy_fight_count(Role = #role{m_holiday_term_begins = MHolidayTermsBegins = #m_holiday_term_begins{fight_count = FightCount, buy_count = BuyCount, boss_endtime = BossEndTime}}) ->
    Now = date:unixtime(),
    case holiday_lib:get_open_holiday(Role, [?hd_7008_func_term_begins, ?hd_97008_func_term_begins, ?hd_997008_func_term_begins]) of
        #holiday{} when Now < BossEndTime ->
            case holiday_term_begins_data:get_const(limit_buy_count) >= BuyCount of
                true ->
                    Expend = [holiday_term_begins_data:get_const(action_num_espensive)],
                    Loss = format:val_to_loss(Expend, holiday_term_begins_buy_fight_count),
                    case role_gain:do(Role, Loss) of
                        {ok, NRole} ->
                            NewBuyCount = BuyCount + 1,
                            NewFightCount = FightCount + 1,
                            log:log_gain(Loss, Role, NRole, ?log_holiday_term_begins_order, util:fbin("关卡挑战次数购买，购买前次数:~w，第~w次购买", [FightCount, NewBuyCount])),
                            NewRole = NRole#role{m_holiday_term_begins = MHolidayTermsBegins#m_holiday_term_begins{buy_count = NewBuyCount, fight_count = NewFightCount}},
                            holiday:push_bid_can_reward(NewRole, ?hd_97008_func_term_begins),
                            {ok, NewRole, NewFightCount, holiday_term_begins_data:get_const(limit_buy_count) - NewBuyCount};
                        {false, #loss{msg = Msg}} ->
                            {false, Msg, FightCount, BuyCount}
                    end;
                _ ->
                    {false, ?T("超出每日购买次数"), FightCount, BuyCount}
            end;
        _ ->
            {false, ?T("活动已结束"), FightCount, BuyCount}
    end.

%% 挑战关卡怪物
-spec combat(#role{}) -> {ok, #role{}} | {false, binary()}.
combat(#role{m_holiday_term_begins = #m_holiday_term_begins{fight_count = Count}}) when Count =< 0 ->
    {false, ?T("挑战次数不足")};
combat(Role = #role{m_holiday_term_begins = #m_holiday_term_begins{order_id = OrderId, boss_endtime = BossEndTime}}) ->
    Now = date:unixtime(),
    case holiday_lib:get_open_holiday(Role, [?hd_7008_func_term_begins, ?hd_97008_func_term_begins, ?hd_997008_func_term_begins]) of
        #holiday{} when Now < BossEndTime ->
                    case OrderId > ?holiday_term_begins_all_order of
                        false ->
                            do_combat(Role);
                        _ ->
                            {false, ?T("已通关最大关卡")}
                    end;
        _ ->
            {false, ?T("挑战已关闭")}
    end.
do_combat(Role = #role{lev = Lev, m_holiday_term_begins = HB = #m_holiday_term_begins{round = Round, difficulty = Difficulty, order_id = OrderId, order_hp = BossHp, fight_count = Count}}) ->
    #formation_sys{type = FormationType, pos_info = PosInfo, hallows_id = HallowsId} = formation:get_sys_formation(Role, ?FORMATION_SYS_TYPE_HOLIDAY_TERM_BEGINS_ORDER),
    UnitRound = holiday_term_begins_data:get_unit_round(Round),
    FormationLev = formation_lib:get_formation_lev(Role, FormationType),
    FightPos = formation_lib:gen_fight_pos(PosInfo, FormationType),
    AtkGroup1 = combat_lib:gen_fight_objects(Role, FightPos),
    AddSkillInfo = holiday_term_begins_data:get_add_skills({UnitRound, Difficulty, OrderId}),
    AtkGroup2 = [add_camp_skill(FO, AddSkillInfo)  || FO <- AtkGroup1],
    AtkGroup = hallows_lib:gen_fight_object(Role, HallowsId) ++ AtkGroup2 ++ sprite_tree:gen_fight_object_type(Role, ?FORMATION_SYS_TYPE_HOLIDAY_TERM_BEGINS_ORDER),
    
    UnitId = holiday_term_begins_data:get_unit_id({UnitRound, Difficulty, OrderId}),
    case unit_data:get(UnitId) of
        #unit_data{formation = {BFormationType, BFormationLev}, name = TarName} ->
            case unit_monster:gen_fight_objects(Lev, UnitId) of
                [DefendListT | _] ->
                    Fun = fun(FO = #fight_object{object_bid = Bid, hp_max = HpMax}, Acc) ->
                        case lists:keyfind(Bid, 1, BossHp) of
                            {_, 0, _} ->
                                Acc;
                            {_, Hp1, HpMax1} ->
                                NewHp = max(1, util:ceil(Hp1/HpMax1 * HpMax)),
                                [FO#fight_object{hp = NewHp} | Acc];
                            _ ->
                                [FO | Acc]
                        end
                          end,
                    DefendList = lists:foldl(Fun, [], DefendListT),
                    CombatMap = unit_data:get_combat_map(UnitId),
                    Args = #{on_role_combat_end => {?MODULE, combat_over, [{UnitId}]},
                        ext_args => [{cli_ext_args, [UnitRound, Difficulty, OrderId]}, {is_show_panel, false}, {save_replay, false}],
                        formation => [{?COMBAT_GROUP_A, FormationType, FormationLev}, {?COMBAT_GROUP_B, BFormationType, BFormationLev}],
                        target_role_name => TarName,combat_map => CombatMap},
                    case combat_lib:start_combat(Role, ?COMBAT_TYPE_HOLIDAY_TERM_BEGINS_ORDER, AtkGroup, [DefendList], Args) of
                        {false, Reason} ->
                            {false, Reason};
                        {ok, _ComPid} ->
                            log:save(join, {Role, ?LS("功能玩法"), ?LS("开学副本关卡挑战")}),
                            NRole = Role#role{m_holiday_term_begins = HB#m_holiday_term_begins{fight_count = Count - 1}},
                            log:save(task, {NRole, 0, OrderId, util:fbin(?LS("难度~w第~w关"), [Difficulty, OrderId]), 93, ?LS("开学副本关卡"), util:fbin(?LS("lev:~w,power:~w"), [Role#role.lev, Role#role.power])}),
                            holiday:push_bid_can_reward(NRole, ?hd_97008_func_term_begins),
                            NewRole = role_trigger:fire([#evt_term_beigns_order{}], NRole),
                            {ok, NewRole}
                    end;
                _ ->
                    {false, ?T("怪物配置有问题")}
            end;
        _ ->
            {false, ?T("怪物不存在")}
    end.

%% @doc 战斗结算
-spec combat_over(#role{}, #combat_result{}, #combat{}, tuple()) -> {ok, #role{}}.
combat_over(Role = #role{m_holiday_term_begins = HB = #m_holiday_term_begins{difficulty = Difficulty, order_id = OrderId}},
        #combat_result{hurt_statistics = HurtStatistics, b_stat_info = StatInfo, result = Result}, #combat{target_role_name = TargetName},
        {UnitId}) ->
    
    NewBossHp = [{Bid, Hp, HpMax}|| #{object_bid := Bid, hp := Hp, hp_max := HpMax} <- StatInfo],
    case Result == ?COMBAT_RESULT_WIN orelse check_is_all_dead(NewBossHp) of
        true ->
            Award = holiday_term_begins_data:get_order_award(UnitId),
            GL = format:val_to_gain(Award, term_begins_order),
            case role_gain:do(Role, GL) of
                {false, #loss{msg = Msg}} ->
                    {false, Msg};
                {false, #gain{msg = Msg}} ->
                    {false, Msg};
                {ok, NRole} ->
                    NewOrderId = OrderId + 1,
                    NewDifficulty = case NewOrderId rem ?holiday_term_begins_difficulty_order =:= 1 of
                                        true ->
                                            Difficulty + 1;
                                        _ ->
                                            Difficulty
                                    end,
                    NewHB = HB#m_holiday_term_begins{order_hp = [], difficulty = NewDifficulty, order_id = NewOrderId},
                    NewRole = NRole#role{m_holiday_term_begins = NewHB},
                    push(NewRole),
                    push_base(NewRole),
                    log:save(task, {NRole, 1, OrderId, util:fbin(?LS("难度~w第~w关"), [Difficulty, OrderId]), 93, ?LS("开学副本关卡"), util:fbin(?LS("lev:~w,power:~w"), [Role#role.lev, Role#role.power])}),
                    holiday:push_bid_can_reward(NRole, ?hd_97008_func_term_begins),
                    sys_conn:pack_send(26703, {UnitId, Result, Award, TargetName, HurtStatistics}),
                    NewRole1 = role_trigger:fire([#evt_term_beigns_win_order{difficulty = Difficulty}], NewRole),
                    {ok, NewRole1}
            end;
        _ ->
            NewHB = HB#m_holiday_term_begins{order_hp = NewBossHp},
            NRole = Role#role{m_holiday_term_begins = NewHB},
            log:save(task, {NRole, 2, OrderId, util:fbin(?LS("难度~w第~w关"), [Difficulty, OrderId]), 93, ?LS("开学副本关卡"), util:fbin(?LS("lev:~w,power:~w"), [Role#role.lev, Role#role.power])}),
            push(NRole),
            push_base(NRole),
            sys_conn:pack_send(26703, {UnitId, Result, [], TargetName, HurtStatistics}),
            {ok, NRole}
    end.

%% 检查是否都死了
check_is_all_dead(BossHp) ->
    Fun = fun({_Bid, 0, _HpMax}) -> true;
        (_) -> false
          end,
    lists:all(Fun, BossHp).

%% 按阵容加成被动技能
add_camp_skill(FO = #fight_object{camp_type = CampType, passive_skills = PassiveSkills, hp_max = HpMax}, AllAddSkills) ->
    SkillLists = [SkillId || {CampTypeT, SkillId} <- AllAddSkills, CampTypeT == CampType orelse CampTypeT == 0],
    AddPassiveSkills = [skill_data:get_skill(AddSkillId)|| AddSkillId<- SkillLists],
    ?DEBUG("活动关卡加技能:~w", [AddPassiveSkills]),
    case lists:keyfind(dot_hp, 1, AllAddSkills) of
        {_, DotHp} ->
            FO#fight_object{passive_skills = PassiveSkills ++ AddPassiveSkills, hp = round(DotHp * HpMax / 100)};
        _ ->
            FO#fight_object{passive_skills = PassiveSkills ++ AddPassiveSkills}
    end.

%% @doc 提交试卷
-spec commit_paper(#role{}, pos_integer()) -> {ok, #role{}, pos_integer()} | {false, binary()}.
commit_paper(Role = #role{pid =  RolePid, m_holiday_term_begins = HB = #m_holiday_term_begins{boss_endtime = BossEndTime, submit_paper = SubmitNum, paper_reward = PaperRewardList}}, Num) ->
    Now = date:unixtime(),
    case holiday_lib:get_open_holiday(Role, [?hd_7008_func_term_begins, ?hd_97008_func_term_begins, ?hd_997008_func_term_begins]) of
        #holiday{} when Now < BossEndTime ->
            Expend = [{holiday_term_begins_data:get_const(paper_item_id), Num}],
            Loss = format:val_to_loss(Expend, commit_paper),
            case role_gain:do(Role, Loss) of
                {ok, NRole} ->
                    log:log_gain(Loss, Role, NRole, ?LS("开学副本提交试卷"), util:fbin("提交试卷数量:~w", [Num])),
                    NewSubmitNum = SubmitNum + Num,
                    holiday_term_begins_boss:send_info(holiday_term_begins_mgr, info, [{commit_paper, paper_count, Num, RolePid}]),
                    IdList = get_id_list(NewSubmitNum, PaperRewardList),
                    NewPaperRewardList = case length(IdList) =:= 0 of
                                             true ->
                                                 PaperRewardList;
                                             _ ->
                                                 PaperRewardList ++ IdList
                                         end,
                    NewRole = NRole#role{m_holiday_term_begins = HB#m_holiday_term_begins{submit_paper = NewSubmitNum, paper_reward = NewPaperRewardList}},
                    {Count, _} = get_paper_count_per(),
                    NewRole1 = role_trigger:fire([#evt_term_beigns_paper{count = NewSubmitNum}], NewRole),
                    holiday:push_bid_can_reward(NewRole1, ?hd_97008_func_term_begins),
                    push_base(NewRole1),
                    {ok, NewRole1, Count};
                {false, #loss{msg = Msg}} ->
                    {false, Msg}
            end;
        _ ->
            {false, ?T("活动已结束，不能再提交试卷！")}
    end.

get_id_list(NewSubmitNum, PaperRewardList) ->
    List = holiday_term_begins_data:paper_award_list(),
    Fun = fun({Id, Count}, Acc) ->
        case NewSubmitNum >= Count andalso lists:keyfind(Id, 1, PaperRewardList) =:= false of
            true ->
                [{Id, ?holiday_term_begins_boss_reward_act} | Acc];
            _ ->
                Acc
        end
    end,
    NewList = lists:foldl(Fun, [], List),
    NewList.

%% 获取全服提交的试卷总数和百分比
get_paper_count_per() ->
    case holiday_term_begins_boss:send_call(?MODULE, do_get_paper_count_per, []) of
        {Count, Per} when is_integer(Count) andalso is_integer(Per) ->
            {Count, Per};
        _ ->
            {0, 0}
    end.

do_get_paper_count_per() ->
    All = holiday_term_begins_data:get_const(collection_quantity),
    case ets:lookup(term_begins_paper, paper_count) of
        [{paper_count, Count} | _] ->
            Per = trunc((Count/All)*1000),
            {Count, Per};
        _ ->
            {0, 0}
    end.

%% @doc 试卷收集进度信息
-spec paper_rate(#role{}) -> ok.
paper_rate(#role{m_holiday_term_begins = #m_holiday_term_begins{submit_paper = SubmitPaper, paper_reward = PaperReward}}) ->
    sys_conn:pack_send(26705, {PaperReward, SubmitPaper}).

%% @doc 领取试卷提交奖励
-spec get_paper_award(#role{}, pos_integer()) -> {ok, #role{}} | {false, binary()}.
get_paper_award(Role = #role{m_holiday_term_begins = HB = #m_holiday_term_begins{paper_reward = PaperReward}}, Id) ->
    case lists:keyfind(Id, 1, PaperReward) of
        {Id, Status} when Status =:= ?holiday_term_begins_boss_reward_act ->
            Award = holiday_term_begins_data:get_award(Id),
            Gain = format:val_to_gain(Award, term_begins_paper_award),
            case role_gain:do_notice(Role, Gain) of
                {ok, NRole} ->
                    log:log_gain(Gain, Role, NRole, ?log_holiday_term_begins_paper, util:fbin(?LS("开学副本试卷收集奖励,Id:~w"), [Id])),
                    NewPaperReward = lists:keyreplace(Id, 1, PaperReward, {Id, ?holiday_term_begins_boss_reward_take}),
                    NewRole = NRole#role{m_holiday_term_begins = HB#m_holiday_term_begins{paper_reward = NewPaperReward}},
                    {ok, NewRole};
                {false, #gain{msg = Msg}} ->
                    {false, Msg}
            end;
        _ ->
            {false, ?T("该奖励不可领取")}
    end.


