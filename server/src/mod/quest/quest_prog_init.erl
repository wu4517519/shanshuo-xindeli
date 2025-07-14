%%----------------------------------------------------
%% 接受任务 进度 值设置
%% @author shawn
%%----------------------------------------------------
-module(quest_prog_init).
-export([
        do/3
        ,update/3
    ]).

-include("common.hrl").
-include("role.hrl").
-include("quest.hrl").
-include("pos.hrl").
-include("package.hrl").
-include("item.hrl").
-include("assets.hrl").
-include("drama.hrl").
-include("combat.hrl").
-include("partner.hrl").
-include("formation.hrl").
-include("star.hrl").
-include("var.hrl").
-include("login.hrl").
-include("adventure.hrl").
-include("endless.hrl").
-include("guild_quest.hrl").
-include("hallows.hrl").
-include("expedition.hrl").
-include("day_goals.hrl").
-include("role_misc.hrl").
-include("holiday_boss.hrl").
-include("home_pet.hrl").

-define(update_prog(Val),
    #quest_progress{target_val = TarVal, value = OldVal} = Prog,
    if
        Val >= TarVal -> Prog#quest_progress{finish = ?true, value = TarVal};
        Val > OldVal -> Prog#quest_progress{value = Val};
        true -> Prog
    end
).

%% doc 初始化所有进度 给每个进度分配一个唯一ID标志 对特殊进度作是否达成判断
-spec do(#role{}, Progress::list(), QuestId :: pos_integer()) -> NewProgs::list().
do(Role, Progress, QuestId) ->
    do(Role, Progress, QuestId, 0, []).

%%------------------------------
%% 内部方法
%%------------------------------

do(_Role, [], _QuestId, _Id, []) -> [];
do(_Role, [], _QuestId, _Id, Progress) -> lists:reverse(Progress);
do(Role, [Prog = #quest_progress{} | T], QuestId, Id, Progress) ->
    NewProg = #quest_progress{} = update(Prog, QuestId, Role),
    do(Role, T, QuestId, Id + 1, [NewProg#quest_progress{id = Id} | Progress]).

%% 进度更新值处理
%% 要求进入指定场景
-spec update(#quest_progress{}, QuestId :: pos_integer(), #role{}) -> #quest_progress{}.
update(Prog = #quest_progress{label = evt_enter_map, target = Target, target_val = TargetVal}, _QuestId, #role{pos = #pos{map_bid = Target}}) ->
    Prog#quest_progress{finish = ?true, value = TargetVal};

%% 物品使用
update(Prog = #quest_progress{label = evt_use_item, target = Target}, _QuestId, _Role = #role{p_eqm = #package{items = Items}}) ->
    case lists:keyfind(Target, #item.base_id, Items) of
        #item{} -> ?update_prog(1);
        _ -> Prog
    end;

%% 物品类型使用
update(Prog = #quest_progress{label = evt_use_item_type, target = Target}, _QuestId, _Role = #role{p_eqm = #package{items = Items}}) ->
    case lists:keyfind(Target, #item.type, Items) of
        #item{} -> ?update_prog(1);
        _ -> Prog
    end;

%% 要求获得物品
update(Prog = #quest_progress{label = evt_get_item, target = Target}, _QuestId, #role{p_bag = Bag, partner_bag = #partner_bag{partner_list = PL}}) when Target > 0 ->
    {_, Num} = package:count(by_base_id, Target, Bag),
    Num2 = length(lists:flatten([[Target ||{_, #item{base_id = Bid}} <- Artifacts, Bid == Target]|| #partner{artifacts = Artifacts} <- PL])),
    ?update_prog(Num + Num2);

%% 获得指定装备品质
update(Prog = #quest_progress{label = evt_get_item, param = [{eqm_quality, Quality}]}, _QuestId, #role{partner_bag = #partner_bag{partner_list = PartnerList}, p_eqm = #package{items = PEqms}}) ->
    Num1 = length(lists:flatten([[1 ||#item{quality = IQuality} <- Eqms, IQuality =:= Quality] || #partner{eqm = Eqms} <- PartnerList])),
    Num2 = lists:sum([Count || #item{quality = IQuality, quantity = Count} <- PEqms, IQuality =:= Quality]),
    Num = Num1 + Num2,
    ?update_prog(Num);

%% 升级
update(Prog = #quest_progress{label = evt_levup}, _QuestId, #role{lev = Lev}) ->
    ?update_prog(Lev);

%% 帮会活跃升级
update(Prog = #quest_progress{label = evt_guild_quest_lev}, _QuestId, #role{m_guild_quest = #m_guild_quest{lev = Lev}}) ->
    ?update_prog(Lev);

%% 登录
update(Prog = #quest_progress{label = evt_cli_loaded, param = []}, _QuestId, #role{login = #login{login_time = Time, logout_time = LogoutTime}}) ->
    case date:is_today_five(Time) orelse date:is_today_five(LogoutTime) of
        true -> ?update_prog(1);
        _ -> Prog
    end;

%% 获得金币
update(Prog = #quest_progress{label = evt_gain_coin}, _QuestId, #role{assets = #assets{coin = Num}}) ->
    ?update_prog(Num);
%% 获得钻石
update(Prog = #quest_progress{label = evt_gain_gold}, _QuestId, #role{assets = #assets{gold = Num}}) ->
    ?update_prog(Num);
%% 获得银币
update(Prog = #quest_progress{label = evt_gain_silver_coin}, _QuestId, #role{assets = #assets{silver_coin = Num}}) ->
    ?update_prog(Num);
%% 获得活跃度
update(Prog = #quest_progress{label = evt_gain_activity}, _QuestId, #role{assets = #assets{activity = Num}, m_var = #m_var{last_reset_time = LastResetTime}}) ->
    case date:is_same_day(LastResetTime, date:unixtime()) of
        true ->  %% 今天发生过重置才补充进度，否则不补
            ?update_prog(Num);
        _ ->
            Prog
    end;

%% 总战力达到X
update(Prog = #quest_progress{label = evt_power, param = []}, _QuestId, #role{power = Power}) ->
    ?update_prog(Power);

%% 拥有X个英雄
update(Prog = #quest_progress{label = evt_partner, param = []}, _QuestId, #role{partner_bag = #partner_bag{partner_list = Partners, partner_decomposes = DecomPoses}}) ->
    PartnerBids = [ Bid || #partner{bid = Bid} <- Partners ],
    AllP = list_util:filter_replicat(PartnerBids ++ DecomPoses),
    ?update_prog(length(AllP));

%% 拥有X个Y星英雄
update(Prog = #quest_progress{label = evt_partner, param = [{star, Star}]}, _QuestId, #role{partner_bag = #partner_bag{partner_list = Partners}}) ->
    List = [P || P = #partner{star = PStar} <- Partners, PStar >= Star],
    ?update_prog(length(List));

%% 拥有M系X个Y星英雄
update(Prog = #quest_progress{label = evt_partner, param = [{star, Star, CampType}]}, _QuestId, #role{partner_bag = #partner_bag{partner_list = Partners}}) ->
    List = [P || P = #partner{star = PStar, camp_type = CampTypeT} <- Partners, PStar >= Star andalso CampTypeT == CampType],
    ?update_prog(length(List));

%% 拥有X个Y星英雄
update(Prog = #quest_progress{label = evt_partner, param = [{bind_star, Star}]}, _QuestId, #role{partner_bag = #partner_bag{partner_list = Partners}}) ->
    List = [P || P = #partner{star = PStar} <- Partners, PStar =:= Star],
    ?update_prog(length(List));

%% 拥有M系X个Y星英雄
update(Prog = #quest_progress{label = evt_partner, param = [{bind_star, Star, CampType}]}, _QuestId, #role{partner_bag = #partner_bag{partner_list = Partners}}) ->
    List = [P || P = #partner{star = PStar, camp_type = CampTypeT} <- Partners, PStar == Star andalso CampTypeT == CampType],
    ?update_prog(length(List));

%% 拥有X个Y星英雄
update(Prog = #quest_progress{label = evt_partner, param = [{bind_star2, Star}]}, _QuestId, #role{partner_bag = #partner_bag{partner_list = Partners}}) ->
    List = [P || P = #partner{star = PStar} <- Partners, PStar >= Star],
    ?update_prog(length(List));

%% 拥有M系X个Y星英雄
update(Prog = #quest_progress{label = evt_partner, param = [{bind_star2, Star, CampType}]}, _QuestId, #role{partner_bag = #partner_bag{partner_list = Partners}}) ->
    List = [P || P = #partner{star = PStar, camp_type = CampTypeT} <- Partners, PStar >= Star andalso CampTypeT == CampType],
    ?update_prog(length(List));

%% 拥有X个Y级英雄
update(Prog = #quest_progress{label = evt_partner, param = [{lev, Lev}]}, _QuestId, #role{partner_bag = #partner_bag{partner_list = Partners}}) ->
    List = [P || P = #partner{lev = PLev} <- Partners, PLev >= Lev],
    ?update_prog(length(List));

%% 拥有X个突破X级的英雄
update(Prog = #quest_progress{label = evt_partner, param = [{break_lev, BreakLev}]}, _QuestId, #role{partner_bag = #partner_bag{partner_list = Partners}}) ->
    List = [P || P = #partner{break_lev = PBreakLev} <- Partners, PBreakLev >= BreakLev],
    ?update_prog(length(List));

%% 拥有X个Y稀有度英雄
update(Prog = #quest_progress{label = evt_partner, param = [{rare_type, RareType}]}, _QuestId, #role{partner_bag = #partner_bag{partner_list = Partners}}) ->
    List = [P || P = #partner{rare_type = PRareType} <- Partners, PRareType =:= RareType],
    ?update_prog(length(List));

%% X个英雄都装备Y个Z品质的装备
update(Prog = #quest_progress{label = evt_partner_eqm, param = [{quality, Quality, Num}]}, _QuestId, #role{partner_bag = #partner_bag{partner_list = Partners}}) ->
    EqmNum = case Num =:= 0 of
                 true -> length(?all_partner_eqm_type);
                 _ -> Num
             end,
    Fun = fun(#partner{eqm = Eqms}, Acc) ->
                  Len = length([1 || #item{quality = EqmQuality} <- Eqms, EqmQuality >= Quality]),
                  case Len >= EqmNum of
                      true -> Acc + 1;
                      false -> Acc
                  end
          end,
    Sum = lists:foldl(Fun, 0, Partners),
    ?update_prog(Sum);

%% X个英雄全身橙装 + 主神器 + 副神器
update(Prog = #quest_progress{label = evt_partner_eqm, param = [{artifact, Quality}]}, _QuestId, #role{partner_bag = #partner_bag{partner_list = Partners}}) ->
    EqmNum = length(?all_partner_eqm_type),
    Fun = fun(#partner{eqm = Eqms, artifacts = Artifacts}, Acc) ->
                  case lists:keyfind(?partner_artifact_type_1, 1, Artifacts) of
                      Art1 when Art1 =/= false ->
                          case lists:keyfind(?partner_artifact_type_2, 1, Artifacts) of
                              Art2 when Art2 =/= false ->
                                  Len = length([1 || #item{quality = EqmQuality} <- Eqms, EqmQuality >= Quality]),
                                  case Len >= EqmNum of
                                      true -> Acc + 1;
                                      false -> Acc
                                  end;
                              _ -> Acc
                          end;
                      _ -> Acc
                  end
          end,
    Sum = lists:foldl(Fun, 0, Partners),
    ?update_prog(Sum);

%% X个英雄全身装备精炼Y级
update(Prog = #quest_progress{label = evt_partner_artifact, param = [{lev, Lev}]}, _QuestId, #role{partner_bag = #partner_bag{partner_list = Partners}}) ->
    EqmNum = length(?all_partner_eqm_type),
    Fun = fun(#partner{eqm = Eqms}, Acc) ->
                  Len = length([1 || #item{enchant = Enchant} <- Eqms, Enchant >= Lev]),
                  case Len >= EqmNum of
                      true -> Acc + 1;
                      false -> Acc
                  end
          end,
    Sum = lists:foldl(Fun, 0, Partners),
    ?update_prog(Sum);

%% 所有英雄总共装备的神器数量
update(Prog = #quest_progress{label = evt_partner_artifact, param = [num]}, _QuestId, #role{partner_bag = #partner_bag{partner_list = Partners}}) ->
    Sum = lists:sum([length(Arts) || #partner{artifacts = Arts} <- Partners]),
    ?update_prog(Sum);

%% 完成剧情
update(Prog = #quest_progress{label = evt_broadcast_drama, target = Target}, _QuestId, #role{m_drama = #m_drama{finished = Ids}}) ->
    case lists:member(Target, Ids) of
        true ->
            ?update_prog(1);
        false ->
            Prog
    end;

%% 提交任务
update(Prog = #quest_progress{label = evt_commit_quest, param = [quest_daily]}, _QuestId, #role{m_quest = #m_quest{daily_finished = FinL}}) ->
    ?update_prog(length(FinL));

%% 拥有X个好友
update(Prog = #quest_progress{label = evt_friend, param = [num]}, _QuestId, Role) ->
    Num = friend:friend_num(Role),
    ?update_prog(Num);

%% 拥有X个跨服好友
update(Prog = #quest_progress{label = evt_friend_cluster, param = [num]}, _QuestId, Role) ->
    Num = length(friend_lib:cross_friends(Role)),
    ?update_prog(Num);

%% 装备X套命格
update(Prog = #quest_progress{label = evt_star_natal, param = [set_num]}, _QuestId, #role{m_star = #m_star{star_list = StarList}}) ->
    Num = length(?all_star_natal_type),
    Sum = length([1 || #star{natals = Natals} <- StarList, length(Natals) >= Num]),
    ?update_prog(Sum);

%% 装备X套Y品质的命格
update(Prog = #quest_progress{label = evt_star_natal, param = [{set_quality_num, Quality}]}, _QuestId, #role{m_star = #m_star{star_list = StarList}}) ->
    NatalNum = length(?all_star_natal_type),
    Fun = fun(#star{natals = Natals}, Acc) ->
                  Len = length([1 || #item{quality = ItemQ} <- Natals, ItemQ >= Quality]),
                  case Len >= NatalNum of
                      true -> Acc + 1;
                      false -> Acc
                  end
          end,
    Sum = lists:foldl(Fun, 0, StarList),
    ?update_prog(Sum);

%% X套星命升级到Y级
update(Prog = #quest_progress{label = evt_star_level_up, param = [{lev, Lev}]}, _QuestId, #role{m_star = #m_star{star_list = StarList}}) ->
    Sum = length([1 || #star{lev = StarLev} <- StarList, StarLev >= Lev]),
    ?update_prog(Sum);

%% X个红色命格升星到X星
update(Prog = #quest_progress{label = evt_star_natal_level_up, param = [{natal, Quality, Star}]}, _QuestId, #role{m_star = #m_star{star_list = StarList}}) ->
    Fun = fun(#star{natals = List}, Acc) ->
                  Acc + length([1 || #item{quality = ItemQ, enchant = Enchant} <- List, ItemQ =:= Quality andalso Enchant >= Star])
          end,
    Sum = lists:foldl(Fun, 0, StarList),
    ?update_prog(Sum);

%% 开启X个阵法
update(Prog = #quest_progress{label = evt_formation_open}, _QuestId, #role{m_formation = #m_formation{list = List}}) ->
    Sum = length(List),
    ?update_prog(Sum);

%% X个阵法达到Y级
update(Prog = #quest_progress{label = evt_formation_level_up, param = [{lev, Lev}]}, _QuestId, #role{m_formation = #m_formation{list = List}}) ->
    Sum = length([1 || F <- List, element(2, F) >= Lev]),
    ?update_prog(Sum);

%% 通关剧情副本
update(Prog = #quest_progress{label = evt_dungeon_pass, param = [chapter], target = Target}, _QuestId, Role) ->
    case dungeon:is_pass(Role, Target) of
        true ->
            ?update_prog(1);
        _ -> Prog
    end;

%% 通关星命塔
update(Prog = #quest_progress{label = evt_star_tower_floor_pass, target = Target}, _QuestId, #role{m_star_tower = #m_star_tower{max_tower = MaxPower}}) ->
    ?update_prog(MaxPower);

%% X个英雄全身装备精炼Y级
update(Prog = #quest_progress{label = evt_partner_enchant_eqm, param = [{lev, EqmLev}]}, _QuestId, #role{partner_bag = #partner_bag{partner_list = Partners}}) ->
    EqmNum = length(?all_partner_eqm_type),
    Fun = fun(#partner{eqm = Eqms}, Acc) ->
                  Len = length([1 || #item{enchant = Enchant} <- Eqms, Enchant >= EqmLev]),
                  case Len >= EqmNum of
                      true -> Acc + 1;
                      false -> Acc
                  end
          end,
    Sum = lists:foldl(Fun, 0, Partners),
    ?update_prog(Sum);

%% 拥有X件Y级装备
update(Prog = #quest_progress{label = evt_partner_enchant_eqm, param = [{enchant, EqmLev}]}, _QuestId, #role{partner_bag = #partner_bag{partner_list = Partners}}) ->
    Fun = fun(#partner{eqm = Eqms}, Acc) ->
        Len = length([1 || #item{enchant = Enchant} <- Eqms, Enchant >= EqmLev]),
        Acc + Len
          end,
    Sum = lists:foldl(Fun, 0, Partners),
    ?update_prog(Sum);

%% 竞技场排名
update(Prog = #quest_progress{label = evt_arena_rank, target = Target}, _QuestId, Role) ->
    BestRank = var:get_var(Role, other, ?var_other_arena_best_rank, 0),
    case BestRank > 0 andalso BestRank =< Target of
        true -> ?update_prog(BestRank);
        _ -> Prog
    end;

%% 竞技场段位
update(Prog = #quest_progress{label = evt_arena_score_lev, target = Target}, _QuestId, Role) ->
    ScoreLev = arena:role_score_lev(Role),
    case ScoreLev >= Target of
        true -> ?update_prog(1);
        _ -> Prog
    end;

%% 进入指定层
update(Prog = #quest_progress{label = evt_adventure_goto_floor, target = Target}, _QuestId, #role{m_adventure = #m_adventure{pass_id = PassId, id = FloorId}}) ->
    case FloorId >= Target orelse PassId >= Target of
        true -> ?update_prog(1);
        _ -> Prog
    end;

%% 圣器总阶数
update(Prog = #quest_progress{label = evt_hallows_all_step}, _QuestId, Role) ->
    AllStep = hallows_lib:get_all_step(Role),
    ?update_prog(AllStep);

%% 圣器解锁数量
update(Prog = #quest_progress{label = evt_hallows_activate}, _QuestId, #role{m_hallows = #m_hallows{hallows_list = List}}) ->
    Count = length(List),
    ?update_prog(Count);

%% 圣器等级
update(Prog = #quest_progress{label = evt_hallows_step}, _QuestId, #role{m_hallows = #m_hallows{hallows_list = List}}) ->
    MaxSteps = [Step || #hallows{step = Step} <- List],
    MaxStep = case MaxSteps =:= [] of
                  true -> 0;
                  _ -> lists:max(MaxSteps)
              end,
    ?update_prog(MaxStep);

%%%% 上阵英雄宝石总等级
%%update(Prog = #quest_progress{label = evt_stone_all_lv}, _QuestId, Role) ->
%%    PL = [partner_lib:get_partner(Role, IdT)|| IdT <- formation_lib:list_partners(Role)],
%%    AllLv = lists:sum([partner_gemstone:get_all_lev(P) || P = #partner{} <- PL]),
%%    ?update_prog(AllLv);
%%
%%%% 单英雄宝石总等级
%%update(Prog = #quest_progress{label = evt_partner_stone_all_lv, target = Target}, _QuestId, #role{partner_bag = #partner_bag{partner_list = PL}}) ->
%%    AllLv = lists:sum([1 || P = #partner{} <- PL, partner_gemstone:get_all_lev(P) >= Target]),
%%    ?update_prog(AllLv);

%% 上阵英雄宝石总等级
update(Prog = #quest_progress{label = evt_endless_pass, target = 0}, _QuestId, #role{m_endless = #m_endless{max_id = MaxId}}) ->
    ?update_prog(MaxId);
update(Prog = #quest_progress{label = evt_endless_pass, target = Target}, _QuestId, #role{m_endless = #m_endless{max_id = MaxId}}) ->
    case MaxId >= Target of
        true -> ?update_prog(1);
        _ -> Prog
    end;

%% 远征修正
update(Prog = #quest_progress{label = evt_expedition_fight, target = Floor, param = [pass]}, _QuestId, #role{m_expedition = #m_expedition{guard_id = GuardId, last_join_time = LastJoinTime}}) ->
    NowFloor = check_expedition_floor(GuardId - 1),
    case NowFloor >= Floor andalso date:is_same_day(LastJoinTime, date:unixtime()) of
        true ->
            ?update_prog(1);
        _ -> Prog
    end;

%% 命格升级到X级
update(Prog = #quest_progress{label = evt_star_natal_level_up, param = [{lev, StarLev}]}, _QuestId, #role{m_star = #m_star{star_list = StarList}}) ->
    Fun = fun(#star{natals = Natals}, Acc) ->
        Len = length([1 || #item{enchant = Enchant} <- Natals, Enchant >= StarLev]),
        Acc + Len
          end,
    Sum = lists:foldl(Fun, 0, StarList),
    ?update_prog(Sum);

%% 符文合成
update(Prog = #quest_progress{label = evt_artifact_compose}, _QuestId, Role) ->
    Sum = var:get_var(Role, acc, ?var_artifact_compound, 0),
    ?update_prog(Sum);

%% 充值补充
update(Prog = #quest_progress{label = evt_pay, param = [rmb]}, _QuestId, #role{id = RoleId, misc = #role_misc{reg_zero_time = RegZeroTime}, m_day_goals = #m_day_goals{end_time = EndTime, period = Period}}) ->
    LimitTime = 1576857599, %% todo 2019-12-20 23:59:59
    StartTime = RegZeroTime + max(0, (Period - 1)) * 7 * 86400,
    case EndTime >= LimitTime andalso StartTime =< LimitTime of
        true when Period == 2 orelse Period == 3 ->
            AddCharge = charge_lib:calc_charge(RoleId, StartTime, date:unixtime()),
            ?update_prog(AddCharge);
        _ -> Prog
    end;

%% 累计充值额度
update(Prog = #quest_progress{label = evt_charge_acc}, _QuestId, #role{assets = #assets{vip_exp = VipExp}}) ->
    ?update_prog(VipExp);

%% 天梯赛排名
update(Prog = #quest_progress{label = evt_sky_ladder_rank, target = Target}, _QuestId, #role{id = RoleId}) ->
    Rank = sky_ladder:role_rank(RoleId),
    case Rank > 0 andalso Rank =< Target of
        true ->
            ?update_prog(1);
        _ -> Prog
    end;

%% 通关活动BOSSX关
update(Prog = #quest_progress{label = evt_pass_holiday_boss, target = Target}, _QuestId, #role{m_holiday_boss = #m_holiday_boss{order_id = OrderId}}) ->
    case OrderId > Target of
        true ->
            ?update_prog(1);
        _ -> Prog
    end;

%% 活动BOSS获得积分
update(Prog = #quest_progress{label = evt_holiday_boss_get_score}, _QuestId, #role{m_holiday_boss = #m_holiday_boss{score = Score}}) ->
    ?update_prog(Score);

%% 完美通关天界副本前X章
update(Prog = #quest_progress{label = evt_dun_heaven_perfectpass, target = Target}, _QuestId, Role) ->
    case dungeon_heaven_lib:is_perfect_over(Role, Target) of
        true -> ?update_prog(1);
        _ -> Prog
    end;

%% 符文重铸出拥有指定技能的符文
update(Prog = #quest_progress{label = evt_artifact_recast_skills, param = [{skill, Skills}]}, _QuestId, Role) ->
    case partner_artifact:get_artifact_by_skills(Role, Skills) of
        L = [_|_] -> ?update_prog(length(L));
        _ -> Prog
    end;

%% 累计领悟10个初级技能
update(Prog = #quest_progress{label = evt_partnerskill_learn, param = [{skill_lev, Lev}]}, _QuestId, Role) ->
    case partner_skill:get_all_skills(Role) of
        L = [_|_] ->
            L2 = [SkillId || SkillId<- L, skill_lib:skill_lev(SkillId) >= Lev],
            ?update_prog(length(L2));
        _ -> Prog
    end;

%% 通关元素神殿X关
update(Prog = #quest_progress{label = evt_element_temple_pass, target = Target, param = [pass]}, _QuestId, Role) ->
    ElementTemplePassInfo = var:get_var(Role, other, ?var_other_element_temple_pass, [{1, 0}, {2, 0}, {3, 0}, {4, 0}, {5, 0}]),
    case [PassInfo || {_, PassInfo} <- ElementTemplePassInfo, PassInfo >= Target] of
        [_|_] -> ?update_prog(1);
        _ -> Prog
    end;

%% 全通关元素神殿X关
update(Prog = #quest_progress{label = evt_element_temple_pass, target = Target, param = [{five_dept_pass}]}, _QuestId, Role) ->
    ElementTemplePassInfo = var:get_var(Role, other, ?var_other_element_temple_pass, [{1, 0}, {2, 0}, {3, 0}, {4, 0}, {5, 0}]),
    case [PassInfo || {_, PassInfo} <- ElementTemplePassInfo, PassInfo < Target] of
        [] -> ?update_prog(1);
        _ -> Prog
    end;

%% 萌宠收藏中不同的珍品数达到X个
update(Prog = #quest_progress{label = evt_get_speciality, target = Target}, _QuestId, Role = #role{m_home_pet = #m_home_pet{acc_items = AccItems}}) ->
    Num = length(AccItems),
    ?update_prog(Num);

%% 萌宠旅行时长累计达到X小时
update(Prog = #quest_progress{label = evt_travel_time, target = Target}, _QuestId, Role = #role{m_home_pet = #m_home_pet{acc_out_time = AccOutTime}}) ->
    Time = util:floor((AccOutTime / 60) / 60),
    ?update_prog(Time);

%% 获得X个永久皮肤
update(Prog = #quest_progress{label = evt_skin}, _QuestId, Role = #role{partner_bag = #partner_bag{partner_skins = PartnerSkins}}) ->
    Num = length([1 || #partner_skin{end_time = 0} <- PartnerSkins]),
    ?update_prog(Num);

%% 其它
update(Prog, _QuestId, _Role) ->
    Prog.

%% 检测当前远征关卡
check_expedition_floor(RefId) when RefId =< 0 -> 0;
check_expedition_floor(GuardId) when is_integer(GuardId)->
    case expedition_data:get_ref(GuardId) of
        #{floor := Floor} -> Floor;
        _ -> check_expedition_floor(GuardId - 1)
    end;
check_expedition_floor(_) -> 0.
