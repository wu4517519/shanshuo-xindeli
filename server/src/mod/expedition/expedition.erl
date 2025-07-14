%%----------------------------------------------------
%% 远征
%%
%% @author yzq <741287960@qq.com>
%%----------------------------------------------------
-module(expedition).
-export([
    gm/2
    ,init/0
    ,login/1
    ,level_up/2
    ,start_combat/4
    , zero_flush/1
    ,init_list/1
    ,push_base_info/1
    ,push_red_point/1
    ,get_target_info/2
    ,get_ext_reward/2
    ,combat_over/4
    ,get_formation/2
    ,can_skip_combat/1
    ,choose_difficulty/2
    ,get_log/2
    ,push_log_info/2
    ,pass_floor/1
]).
-include("common.hrl").
-include("role.hrl").
-include("expedition.hrl").
-include("arena.hrl").
-include("formation.hrl").
-include("partner.hrl").
-include("gain.hrl").
-include("log.hrl").
-include("combat.hrl").
-include("trigger.hrl").
-include("holiday.hrl").
-include("assets.hrl").
-include_lib("stdlib/include/ms_transform.hrl").

-spec gm(#role{}, tuple()) -> {ok, #role{}}.
gm(Role, {next_guard}) ->
    {ok, Role}.

%% @doc 初始化
-spec init() -> #m_expedition{}.
init() -> #m_expedition{}.

%% @doc 登录处理
-spec login(#role{}) -> {ok, #role{}}.
login(Role = #role{platform = <<"verifyios">>}) ->
    NRole = init_list(Role),
    {ok, NRole};
login(Role) ->
    {ok, Role}.

%% @doc 角色升级
-spec level_up(#role{}, #role{}) -> {ok, #role{}}.
level_up(_, Role) ->
    {ok, Role}.

-spec zero_flush(#role{}) -> {ok, #role{}}.
zero_flush(Role = #role{max_power = MaxPower, m_expedition = #m_expedition{guard_id = GuardId, difficulty = Difficulty, max_difficulty = MaxDifficulty, last_join_time = LastJoinTime}}) ->
    NRole = Role#role{m_expedition = #m_expedition{last_join_time = LastJoinTime, last_difficulty = {Difficulty, max(0, GuardId - 1)}, max_difficulty = MaxDifficulty, max_power = MaxPower}}, %% 完全初始化
    push_base_info(NRole),
    sys_conn:pack_send(24413, {}),
    {ok, NRole}.

push_base_info(Role = #role{m_expedition = #m_expedition{guard_id = Id, list = List, difficulty = Difficulty, max_difficulty = MaxDifficulty}}) ->
    BoxList = expedition_data:type_list(?expedition_type_box),
    Fun = fun(BoxId) ->
        case lists:keyfind(BoxId, #expedition_f.id, List) of
            #expedition_f{type = ?expedition_type_box, status = ?expedition_status_finish} -> true;
            _ ->false
        end
    end,
    CliL = lists:filter(Fun, BoxList),
    FunR = fun(#expedition_f{status = ?expedition_status_finish, items = Items}, Acc) ->
                case is_open_holiday(Role) of
                       1 ->
                           AddItems = [{ItemId, util:ufloor(Num * 0.1)} ||{ItemId, Num} <- Items, ItemId =:= ?assets_expedition_medal],
                           ItemsT = item_lib:merge(AddItems, Items),
                           item_lib:merge(ItemsT, Acc);
                       _ ->
                           item_lib:merge(Items, Acc)
                end;
            (_, Acc) -> Acc
        end,
    CliReward = lists:foldl(FunR, [{1,0},{25,0}], List),
    sys_conn:pack_send(24400, {Id, Difficulty, MaxDifficulty, CliL, CliReward}),
    ok.

push_red_point(#role{m_expedition = #m_expedition{partner_hp = PartnerHp, guard_id = GuardId, list = List, employ = EmployL}, partner_bag = #partner_bag{partner_list = PartnerL}}) ->
    case lists:keyfind(GuardId, #expedition_f.id, List) of
        #expedition_f{type = ?expedition_type_guard, power = Power, status = ?expedition_status_start} ->
            Fun = fun(#partner{power = PartnerPower, id = Id}) ->
                        case lists:keyfind(Id, 1, PartnerHp) of
                            {_, 0} -> false;
                            _ -> util:if_true(PartnerPower >= Power * (expedition_data:get_const(red_war_ratio) / 1000), true, false)
                        end;
                    ({Id, _, _, _, _, _, PartnerPower, ?false, _Ext}) ->
                        case lists:keyfind(Id, 1, PartnerHp) of
                            {_, 0} -> false;
                            _ -> util:if_true(PartnerPower >= Power * (expedition_data:get_const(red_war_ratio) / 1000), true, false)
                        end;
                    (_) -> false
                end,
            IsShow = lists:any(Fun, EmployL ++ PartnerL),
            sys_conn:pack_send(24410, {util:if_true(IsShow, ?true, ?false)});
        _ ->
            sys_conn:pack_send(24410, {0})
    end,
    ok.

init_list(Role) ->
    Role.

create_exped_new(Role, Difficulty, AutoId) ->
    Ids = expedition_data:ids(),
    create_exped_new(Ids, Role, Difficulty, AutoId, []).

create_exped_new([], Role, _Difficulty, _AutoId, Reward) ->
    {Role, Reward};
create_exped_new([Id|Other], Role = #role{m_expedition = MExepedition = #m_expedition{list = List, max_power = MaxPower}}, Difficulty, AutoId, AccReward) ->
    case expedition_data:get_ref(Id) of
        #{type := ?expedition_type_box} ->
            {Reward, _} = expedition_data:new_reward({Difficulty, Id, MaxPower}),
            Status = util:if_true(AutoId >= Id, ?expedition_status_start, ?expedition_status_not_open),
            Expedition = #expedition_f{id = Id, status = Status, type = ?expedition_type_box, items = Reward},
            NewList = lists:keystore(Id, #expedition_f.id, List, Expedition),
            NRole = Role#role{m_expedition = MExepedition#m_expedition{list = NewList}},
            create_exped_new(Other, NRole, Difficulty, AutoId, AccReward);
        #{type := ?expedition_type_guard} when AutoId >= Id ->
            Expedition = #expedition_f{guards = Guards, items = Reward} = match_player_new(Role, Id),
            TargetPartnerHp = [{PId, 0} || #expedition_f_pos{id = PId} <- Guards],
            NewExpedition = Expedition#expedition_f{status = ?expedition_status_finish, partner_hp = TargetPartnerHp},
            NewList = lists:keystore(Id, #expedition_f.id, List, NewExpedition),
            NewAccReward = item_lib:merge(Reward, AccReward),
            create_exped_new(Other, Role#role{m_expedition = MExepedition#m_expedition{list = NewList}}, Difficulty, AutoId, NewAccReward);
        _ ->
            create_exped_new(Other, Role, Difficulty, AutoId, AccReward)
    end.

%% 通关下一关
pass_exped_new(Role = #role{m_expedition = MExpedition = #m_expedition{guard_id = Id, list = List}}) ->
    case expedition_data:get_ref(Id) of
        #{type := ?expedition_type_guard} ->
            Expedition = match_player_new(Role, Id),
            NewList = lists:keystore(Id, #expedition_f.id, List, Expedition),
            Role#role{m_expedition = MExpedition#m_expedition{list = NewList}};
        #{type := ?expedition_type_box} ->
            case lists:keyfind(Id, #expedition_f.id, List) of
                Ef = #expedition_f{status = ?expedition_status_not_open, type = ?expedition_type_box} ->
                    NewEf = Ef#expedition_f{status = ?expedition_status_start},
                    NewList = lists:keystore(Id, #expedition_f.id, List, NewEf),
                    NRole = Role#role{m_expedition = MExpedition#m_expedition{guard_id = Id + 1, list = NewList}},
                    pass_exped_new(NRole);
                _ ->
                    ?ERR("~ts的远征通关奖励出错了Id:【~w】", [Role#role.name, Id]),
                    Role
            end;
        _ ->
            Role
    end.

match_player_new(Role = #role{id = RoleId, m_expedition = #m_expedition{max_power = MaxPower, difficulty = Difficulty}}, Id) ->
    MappingPower = case Difficulty of
                       1 -> min(MaxPower, expedition_data:get_const(easy_mapping_power));
                       2 -> min(MaxPower, expedition_data:get_const(difficult_mapping_power));
                       3 -> min(MaxPower, expedition_data:get_const(hell_mapping_power))
                   end,
    {Reward, PowerRange} = expedition_data:new_reward({Difficulty, Id, MappingPower}),
    MatchPowers = [{round(MinPowerRatio * MappingPower / 1000), round(MaxPowerRatio * MappingPower / 1000)} || {MinPowerRatio, MaxPowerRatio} <- PowerRange],
    case do_match_by_power(MatchPowers, [RoleId]) of
        {ok, L1} -> %% 根据条件搜索
            L2 = [{abs(MappingPower - R#arena_role.power), R} || R <- L1],
            L3 = lists:sublist(lists:keysort(1, L2), 5),
            L4 = [R || {_, R} <- L3],
            gen_expedition_f(Role, Id, util:shuffle(L4), Reward);
        _ ->
            gen_robot(Role, Id, Reward)
    end.

do_match_by_power([], _ExcludeRoleIds) ->
    false;
do_match_by_power([{MinPower, MaxPower} | T], ExcludeRoleIds) ->
    MS = ets:fun2ms(fun(R = #arena_role{power = Power}) when Power >= MinPower andalso Power =< MaxPower -> R end),
    case ets:select(arena_role, MS, 10) of
        {L1, _}  -> %% 根据条件搜索
            case [I || I = #arena_role{id = RoleId} <- L1, not lists:member(RoleId, ExcludeRoleIds)] of
                L2 = [_ | _] -> {ok, L2};
                _ -> do_match_by_power(T, ExcludeRoleIds)
            end;
        _ -> do_match_by_power(T, ExcludeRoleIds)
    end.

gen_expedition_f(Role, Id, [], Reward) ->
    gen_robot(Role, Id, Reward);
gen_expedition_f(Role, Id, [#arena_role{id = TarRoleId, name = Name, lev = Lev, face = Face, power = Power} | T], Reward) ->
    case role_robot:get_role(TarRoleId) of
        {ok, Robot = #role_robot{partners = Partners}} ->
            #formation_sys{pos_info = PosInfo} = formation:get_sys_formation(Robot, ?FORMATION_SYS_TYPE_ARENA),
            case length(PosInfo) < 4 of  %% 匹配人数小于4的，就重新筛选
               true ->
                   gen_expedition_f(Role, Id, T, Reward);
               _ ->
                   #formation_sys{pos_info = PosInfo, type = FormationType, hallows_id = HallowsId} = formation:get_sys_formation(Robot, ?FORMATION_SYS_TYPE_ARENA),
                   Fun = fun(#formation_pos{pos = Pos, id = PId}) ->
                       #partner{bid = Bid, use_skin = UseSkin, lev = PLev, break_lev = BreakLev, quality = Quality, star = Star, power = PtnPower, all_attr = #attr{speed = Speed, atk = Atk, def = Def, hp_max = HpMax}} = lists:keyfind(PId, #partner.id, Partners),
                       #expedition_f_pos{pos = Pos, id = PId, ext = [{?FIGHT_OBJECT_EXTRA_SKIN, UseSkin}], bid = Bid, break_lev = BreakLev, lev = PLev, quality = Quality, star = Star, power = PtnPower, speed = Speed, atk = Atk, def = Def, hp = HpMax}
                   end,
                   PList = [Fun(I) || I <- PosInfo],
                   HalfAvgPower = ((formation:get_sys_formation_power(Role, ?FORMATION_SYS_TYPE_ARENA))/length(PosInfo))/2,
                   case is_under(PList, HalfAvgPower, 0) of
                       true ->
                           gen_expedition_f(Role, Id, T, Reward);
                       false ->
                           ?DEBUG("成功匹配到玩家:~ts==idx:~w power:~w pos_info:~w", [Name, Id, Power, PosInfo]),
                           #expedition_f{id = Id, role_id = TarRoleId, name = Name, lev = Lev, face = Face, power = Power, status = ?expedition_status_not_open, guards = PList, formation_type = FormationType, hallows_id = HallowsId, items = Reward}
                   end
            end;
        _ ->
            gen_expedition_f(Role, Id, T, Reward)
    end;
gen_expedition_f(Role, Id, _Args, Reward) ->
    ?ERR("远征匹配有些问题 ~w", [_Args]),
    gen_robot(Role, Id, Reward).
gen_robot(Role = #role{partner_bag = #partner_bag{partner_list = PartnerList}, m_expedition = #m_expedition{difficulty = Difficulty, max_power = MaxPower}}, Id, Reward) ->
    MappingPower = case Difficulty of
                       1 -> min(MaxPower, expedition_data:get_const(easy_mapping_power));
                       2 -> min(MaxPower, expedition_data:get_const(difficult_mapping_power));
                       3 -> min(MaxPower, expedition_data:get_const(hell_mapping_power))
                   end,
    {RobotIds, Powers} = robot_range(Id, MappingPower, 10, Difficulty),
    {MinRatio, MaxRatio} = util:rand_list(Powers),
    PowerRatio = util:rand(MinRatio, MaxRatio),
    Power = round(MappingPower * PowerRatio / 1000),
    {RobotId, _} = util:rand_list(RobotIds, 2),
    Name1 = util:rand_list(random_name_data:arena_list(1)),
    Name2 = util:rand_list(random_name_data:arena_list(2)),
    Name3 = util:rand_list(random_name_data:arena_list(3)),
    Name = <<Name1/binary, Name2/binary, Name3/binary>>,
    MaxNum = max(1, min(5, length(PartnerList))),
    AvgPower = Power div MaxNum,
    #{partners := Partners, formation := FormationType, lev := Lev1, face := Face, hallows := {HallowsId, _, _}} = robot:get(Role, RobotId, #{power => AvgPower, max_num => MaxNum}),
    PList = [#expedition_f_pos{pos = PId, ext = [{?FIGHT_OBJECT_EXTRA_SKIN, UseSkin}], id = PId, bid = Bid, lev = PLev, break_lev = BreakLev, star = Star, power = Power1, attr_ratio = PowerRatio, speed = Speed, atk = Atk, def = Def, hp = HpMax} || #partner{id = PId, use_skin = UseSkin, bid = Bid, lev = PLev, break_lev = BreakLev, star = Star, power = Power1, all_attr = #attr{speed = Speed, atk = Atk, def = Def, hp_max = HpMax}} <- Partners],
    ExpedPower = lists:sum([PPower || #partner{power = PPower} <- Partners]),
    #expedition_f{id = Id, name = Name, lev = Lev1, face = Face, formation_type = FormationType, robot_id = RobotId, power = ExpedPower, guards = PList, status = ?expedition_status_not_open, hallows_id = HallowsId, items = Reward}.

%% @doc .判断队伍中是否有3个及以上英雄的战力低于队伍英雄平均战斗力的50%
is_under(_Partners, _HalfAvgPower, Num) when Num >= 3->
    true;
is_under([], _HalfAvgPower, _Num) ->
    false;
is_under([#expedition_f_pos{power = Power} | T], HalfAvgPower, Num) ->
    case Power < HalfAvgPower of
        true ->
            NewNum = Num + 1,
            is_under(T, HalfAvgPower, NewNum);
        false ->
            is_under(T, HalfAvgPower, Num)
    end.

%% @doc 战斗发起
-spec start_combat(#role{}, pos_integer(), pos_integer(), list()) -> {ok, #role{}} | {false, bitstring()}.
start_combat(Role = #role{id = RoleId, m_expedition = #m_expedition{guard_id = GuardId, difficulty = Difficulty}}, FormationType, HallowsId, PosInfo) ->
    case check_can_combat([is_pass, gen_fight], Role, #{pos_info => PosInfo, guard_id => GuardId, formation => FormationType, hallows => HallowsId}) of
        {false, Reason} ->
            {false, Reason};
        #{atk_group := AtkGroup, def_group := DefGroup, def_formation := BFormationType, target_name := TarName, used_employ := UEmploy} ->
            Now = date:unixtime(),
            Args = #{on_role_combat_end => {?MODULE, combat_over, [{Difficulty, GuardId, UEmploy, Now, FormationType, BFormationType}]}, formation => [{?COMBAT_GROUP_A, FormationType, 1}, {?COMBAT_GROUP_B, BFormationType, 1}], target_role_name => TarName, ext_args => [{save_replay, true}]},
            case combat_lib:start_combat(Role, ?COMBAT_TYPE_EXPEDITION, AtkGroup, [DefGroup], Args) of
                {false, Reason} ->
                    {false, Reason};
                {ok, _ComPid} ->
                    PosInfo0 = [ {Pos, PId} || {Pos, OwnId, OwnSrvId, PId} <- PosInfo, {OwnId, OwnSrvId} =:= RoleId],
                    {ok, NRole} = case formation:set_sys_formation(Role, ?FORMATION_SYS_TYPE_EXPEDITION, FormationType, PosInfo0, HallowsId) of
                                      {ok, Role1} ->
                                          {ok, Role1};
                                      _ ->
                                          {ok, Role}
                                  end,
                    #{floor := Floor} = expedition_data:get_ref(GuardId),
                    log:save(task, {NRole, 0, Difficulty * 100 + Floor, util:fbin(?T("难度~w第~w关"), [Difficulty, Floor]), 95, ?LS("远征"), util:fbin(?T("lev:~w,power:~w"), [Role#role.lev, Role#role.power])}),
                    {ok, NRole}
            end;
        _ ->
            {false, ?T("发起挑战失败")}
    end.
gen_def_fight_objects(Role = #role{m_expedition = #m_expedition{difficulty = Difficulty, max_power = MaxPower, guard_id = GuardId}}, #expedition_f{role_id = TarRoleId, robot_id = RobotId, power = Power, guards = PosInfo}) when RobotId > 0 ->
    AttrZoom = expedition_data:robot_attr_zoom({Difficulty, GuardId, MaxPower}),
    FOL0 = robot:gen_fight_objects(Role, RobotId, #{power => Power div length(PosInfo), max_num => length(PosInfo), base_ratio => AttrZoom}, TarRoleId),
    Fun = fun(FO2 = #fight_object{object_id = OId, object_type = ?FIGHT_TYPE_PARTNER}) ->
                case lists:keyfind(OId, #expedition_f_pos.id, PosInfo) of
                    #expedition_f_pos{lev = PLev} ->
                        FO2#fight_object{lev = PLev};
                    _ ->
                        FO2
                end;
            (FO3) -> FO3
        end,
    FOL = [Fun(FO) || FO <- FOL0],
    {ok, FOL};
gen_def_fight_objects(Role= #role{m_expedition = #m_expedition{difficulty = Difficulty, max_power = MaxPower, guard_id = GuardId}}, AF = #expedition_f{role_id = TarRoleId, guards = PosInfo, hallows_id = HallowsId}) ->
    case role_robot:get_role(TarRoleId) of
        {ok, Robot} ->
            AttrZoom = expedition_data:match_attr_zoom({Difficulty, GuardId, MaxPower}),
            Obj = [gen_def_fight_objects_(P, AF, Robot, Role, AttrZoom) || P <- PosInfo],
            {ok, sprite_tree:gen_fight_object(Robot) ++ hallows_lib:gen_fight_object(Robot, HallowsId) ++ Obj};
        _ ->
            {false, ?T("获取对方数据失败")}
    end.
gen_def_fight_objects_(#expedition_f_pos{pos = Pos, id = PId, bid = Bid, lev = Lev, star = Star, speed = Speed, atk = Atk, def = Def, hp = Hp, break_lev = BreakLev}, #expedition_f{formation_type = FormationType}, #role_robot{id = RoleId, partners = Partners, name = Name}, Role, AttrZoom) ->
    #formation_data{pos = FightPos} = formation_data:get_formation(FormationType),
    Pos1 = list_util:keyfind(Pos, FightPos),
    P = #partner{all_attr = AllAttr} =
        case lists:keyfind(PId, #partner.id, Partners) of
            P0 = #partner{} -> P0;
            _ ->
                ?INFO("玩家[~ts]伙伴已不存在:~w", [Name, Bid]),
                BaseData = #partner_base_data{} = partner_data:get_base(Bid),
                P0 = partner:init_partner(Role, BaseData, PId, Lev, Star),
                partner_lib:calc_attr(Role, P0#partner{break_lev = BreakLev})
        end,
    AllAttrT = AllAttr#attr{speed = Speed, atk = Atk, def = Def, hp = Hp, hp_max = Hp},
    NewAllAttr = attr_calc:base_ratio(AttrZoom, AllAttrT),
    P1 = P#partner{all_attr = NewAllAttr, lev = Lev, star = Star, break_lev = BreakLev},
    FO1 = partner_lib:gen_fight_object(RoleId, 0, P1, combat_lib:is_leader(Pos), RoleId, ?true),
    FO1#fight_object{pos = Pos1}.
get_fight_object([], _Role, L, UEmployL, _PartnerHp, _PosInfo, _PBids) ->
    {ok, L, UEmployL};
get_fight_object([{_, _, _, 0} | T], Role, L, UEmployL, PartnerHp, PosInfo, PBids)  ->
    get_fight_object(T, Role, L, UEmployL, PartnerHp, PosInfo, PBids);
get_fight_object([{Pos, Rid, SrvId, Id} | T], Role = #role{id = RoleId}, L, UEmployL, PartnerHp, PosInfo, PBids) when {Rid, SrvId} =:= RoleId orelse {Rid, SrvId} =:= {0, <<>>}->
    case [1 || {Pos2, Rid2, SrvId2, Id2} <- T, Id2 > 0, (Pos =:= Pos2 orelse (Id =:= Id2 andalso {Rid2,SrvId2} =:= RoleId ))] of
        [] ->
            case partner_lib:get_partner(Role, Id) of
                false ->
                    get_fight_object(T, Role, L, PartnerHp, UEmployL, PosInfo, PBids);
                #partner{end_time = EndTime} when EndTime =/= 0 ->
                    {false, ?T("赋能英雄无法参与远征")};
                Partner = #partner{bid = Bid} ->
                    case lists:member(Bid, PBids) of
                        false ->
                            FO1 = partner_lib:gen_fight_object(Role, Partner, combat_lib:is_leader(Pos)),
                            #formation_fight_info{fight_pos = FightPos} = lists:keyfind(Pos, #formation_fight_info.pos, PosInfo),
                            FO2 = #fight_object{hp_max = HpMax} = FO1#fight_object{pos = FightPos},
                            case lists:keyfind(Id, 1, PartnerHp) of
                                {_, 0} ->
                                    get_fight_object(T, Role, L, UEmployL, PartnerHp, PosInfo, [Bid | PBids]);
                                {Id, HpPer} ->
                                    get_fight_object(T, Role, [FO2#fight_object{hp = round(HpPer * HpMax / 100)} | L], UEmployL, PartnerHp, PosInfo, [Bid | PBids]);
                                _ ->
                                    get_fight_object(T, Role, [FO2 | L], UEmployL, PartnerHp, PosInfo, [Bid | PBids])
                            end;
                        _ ->
                            {false, ?T("不能上阵重复英雄")}
                    end
            end;
        _ ->
            {false, ?T("不能上阵重复英雄")}
    end;
get_fight_object([{Pos, Rid, SrvId, Id} | T], Role = #role{id = RoleId, m_expedition = #m_expedition{employ = EmployL}}, L, UEmployL, PartnerHp, PosInfo, PBids) ->
    case [1 || {Pos2, Rid2, SrvId2, Id2} <- T, Id2 > 0, (Pos =:= Pos2 orelse {Rid,SrvId,Id} =:= {Rid2,SrvId2,Id2})] of
        [] ->
            case lists:keyfind({{Rid,SrvId}, Id}, 1, EmployL) of
                false ->
                    ?ERR("~w的支援英雄 {~w, ~w} ~w 不存在了3", [RoleId, Rid, SrvId, Id]),
                    {false, ?T("支援英雄不存在")};
                {_, RName, Bid, PLev, Star, BreakLev, Power, ?false, Ext}  ->
                    case lists:member(Bid, PBids) of
                        false ->
                            Fun = fun(#fight_object{master_id = MasterId}) when MasterId =/= RoleId -> true;
                                (_) -> false
                            end,
                            case lists:any(Fun, L) of
                                false ->
                                    Partner =
                                        case role_robot:get_partner({Rid,SrvId}, Id) of
                                            {ok, P2 = #partner{}} -> P2;
                                            _ ->
                                                ?INFO("玩家[~ts]英雄已不存在:~w", [RName, Bid]),
                                                BaseData = #partner_base_data{} = partner_data:get_base(Bid),
                                                P0 = partner:init_partner(Role, BaseData, Id),
                                                partner_lib:calc_attr(Role, P0#partner{lev = PLev, star = Star, break_lev = BreakLev, power = Power, use_skin = list_util:keyfind(?FIGHT_OBJECT_EXTRA_SKIN, Ext, 0)})
                                        end,
                                    FO1 = partner_lib:gen_fight_object({Rid,SrvId}, self(), Partner, combat_lib:is_leader(Pos), {Rid,SrvId}, ?false),
                                    #formation_fight_info{fight_pos = FightPos} = lists:keyfind(Pos, #formation_fight_info.pos, PosInfo),
                                    FO2 = #fight_object{hp_max = HpMax} = FO1#fight_object{pos = FightPos},
                                    case lists:keyfind({{Rid,SrvId}, Id}, 1, PartnerHp) of
                                        {_, 0} ->
                                            get_fight_object(T, Role, L, UEmployL, PartnerHp, PosInfo, [Bid | PBids]);
                                        {Id, HpPer} ->
                                            get_fight_object(T, Role, [FO2#fight_object{hp = round(HpPer * HpMax / 100)} | L], [{{Rid,SrvId},Id}|UEmployL], PartnerHp, PosInfo, [Bid | PBids]);
                                        _ ->
                                            get_fight_object(T, Role, [FO2 | L], [{{Rid,SrvId},Id}|UEmployL], PartnerHp, PosInfo, [Bid | PBids])
                                    end;
                                _ ->
                                    {false, ?T("每次只能上阵一个支援英雄")}
                            end;
                        _ ->
                            {false, ?T("不能上阵重复英雄")}
                    end;
                _ ->
                    {false, ?T("已经使用过该支援英雄了")}
            end;
        _ ->
            {false, ?T("不能上阵重复英雄")}
    end.

check_can_combat([is_pass|Other], Role = #role{m_expedition = #m_expedition{list = List}}, Cache = #{guard_id := GuardId}) ->
    case lists:keyfind(GuardId, #expedition_f.id, List) of
        #expedition_f{type = ?expedition_type_guard, status = ?expedition_status_finish} ->
            {false, ?T("该关卡已挑战")};
        Ef = #expedition_f{type = ?expedition_type_guard, partner_hp = PartnerHp, name = TarName, formation_type = BFormationType} ->
            case gen_def_fight_objects(Role, Ef) of
                {false, Reason} ->
                    {false, Reason};
                {ok, DefGroup0} ->
                    DefGroup = combat_lib:init_fight_object_hp(DefGroup0, PartnerHp),
                    check_can_combat(Other, Role, Cache#{def_group => DefGroup, target_name => TarName, def_formation => BFormationType})
            end;
        _ ->
            {false, ?T("该关卡无法挑战")}
        end;
check_can_combat([formation|Other], Role = #role{m_formation = #m_formation{list = List}}, Cache = #{formation := FormationType}) ->
    case lists:keyfind(FormationType, 1, List) of
        false ->
            {false, ?T("相关阵法不存在或未激活")};
        _ ->
            check_can_combat(Other, Role, Cache)
    end;
check_can_combat([gen_fight|Other], Role = #role{m_expedition = #m_expedition{partner_hp = PartnerHp}}, Cache = #{formation := FormationType, pos_info := PosInfo, hallows := Hallows}) ->
    FightPos = formation_lib:gen_fight_pos(PosInfo, FormationType),
    case get_fight_object(PosInfo, Role, [], [], PartnerHp, FightPos, []) of
        {false, Msg} ->
            {false, Msg};
        {ok, [], _} ->
            {false, ?T("至少上阵一个英雄")};
        {ok, AtkGroup, UEmploy} ->
            NewAtkGroup = sprite_tree:gen_fight_object(Role) ++ hallows_lib:gen_fight_object(Role, Hallows) ++ AtkGroup,
            check_can_combat(Other, Role, Cache#{atk_group => NewAtkGroup, used_employ => UEmploy});
        _ ->
            ?ERR("远征生成英雄失败"),
            {false, ?T("英雄生成失败")}
    end;
check_can_combat([], _Role, Cache) ->
    Cache.


%% @doc 战斗结束处理
-spec combat_over(#role{}, #combat_result{}, #combat{}, tuple()) -> {ok, #role{}, list()}.
combat_over(Role = #role{id = RoleId, max_power = MaxPower, m_expedition = MExpedition = #m_expedition{guard_id = GuardId, partner_hp = PartnerHp, list = List, employ = EmployL, max_difficulty = MaxDifficulty}}, CombatResult = #combat_result{result = ?COMBAT_RESULT_WIN, a_stat_info = ARemainHp, hurt_statistics = HurtStatistics}, Combat, {Difficulty, Id, UEmployL, CombatTime, FormationType, BFormationType}) ->
    Now = date:unixtime(),
    case date:is_same_day(CombatTime, Now) of
        true ->
            case lists:keyfind(Id, #expedition_f.id, List) of
                ExpeditionF = #expedition_f{role_id = TarId, guards = Guards, items = Items, name = BName, lev = BLev} ->
                    #{floor := Floor} = expedition_data:get_ref(Id),
                    TargetPartnerHp = [{PId, 0} || #expedition_f_pos{id = PId} <- Guards],
                    NewExpeditionF = ExpeditionF#expedition_f{status = ?expedition_status_finish, partner_hp = TargetPartnerHp},
                    NewList = lists:keyreplace(Id, #expedition_f.id, List, NewExpeditionF),
                    NewEmployL = [{EId, RName, Bid, PLev, Star, BreakLev, Power, util:if_true(lists:member(EId, UEmployL), ?true, Flag), Ext}  || {EId, RName, Bid, PLev, Star, BreakLev, Power, Flag, Ext} <- EmployL],
                    NewPartnerHp = merge_partner_hp(ARemainHp, RoleId, PartnerHp),
                    NewMaxDifficulty = util:if_true(Floor >= ?expedition_max_floor andalso Difficulty > MaxDifficulty, Difficulty, MaxDifficulty),
                    NewMexpedition = MExpedition#m_expedition{guard_id = GuardId + 1, list = NewList, partner_hp = NewPartnerHp, employ = NewEmployL, max_difficulty = NewMaxDifficulty},
                    Role1 = Role#role{m_expedition = NewMexpedition},
                    NewItems = case is_open_holiday(Role) of
                                   1 ->
                                       AddItems = [{ItemId, util:ufloor(Num * 0.1)} ||{ItemId, Num} <- Items, ItemId =:= ?assets_expedition_medal],
                                       item_lib:merge(AddItems, Items);
                                   _ ->
                                       Items
                               end,
                    {ok, Role2, RewardItems} = drop_lib:gain_combat_drop(Role1, Combat, ?COMBAT_RESULT_WIN, NewItems, ?log_expedition, util:fbin("远征通关难度Id[~w][~w] ", [Difficulty, Id])),
                    Role3 = role_trigger:fire([#evt_expedition_fight{round = Floor, difficulty = Difficulty}, #evt_expedition_fight_count{}, #r_evt_expedition_pass{cache = #{difficulty => Difficulty, floor => Floor}}], Role2),
                    NewRole = pass_exped_new(Role3),
                    LogData = to_log(NewRole, CombatResult, TarId, BName, BLev, FormationType, BFormationType, Difficulty, GuardId, HurtStatistics),
                    expedition_mgr:info({add_log, RoleId, GuardId, LogData}),
                    push_base_info(NewRole),
                    push_red_point(NewRole),
                    expedition_employ:push_partner_info(NewRole),
                    log:save(join, {NewRole, ?LS("功能玩法"), ?LS("远征")}),
                    log:save(task, {NewRole, 1, Difficulty * 100 + Floor, util:fbin(?T("难度~w第~w关"), [Difficulty, Floor]), 95, ?LS("远征"), util:fbin(?T("lev:~w,power:~w"), [Role#role.lev, Role#role.power])}),
                    {ok, NewRole, RewardItems};
                _D ->  %% 莫名其妙地消失了一关
                    ?ERR("【~ts】的远征关卡【~w】消失了",[Role#role.name, GuardId]),
                    ok
            end;
        _ ->  %% 刚好重置过程中挑战，奖励补发
            {Reward, _} = expedition_data:new_reward({Difficulty, Id, MaxPower}),
            NewReward = case is_open_holiday(Role) of
                            1 ->
                                AddReward = [{ItemId, util:ufloor(Num * 0.1)} ||{ItemId, Num} <- Reward, ItemId =:= ?assets_expedition_medal],
                                item_lib:merge(AddReward, Reward);
                            _ ->
                                Reward
                        end,
            {ok, Role1, RewardItems} = drop_lib:gain_combat_drop(Role, Combat, ?COMBAT_RESULT_WIN, NewReward, ?log_expedition, util:fbin("重置后远征通关难度Id[~w][~w] ", [Difficulty, Id])),
            #{floor := Floor} = expedition_data:get_ref(Id),
            NewRole = role_trigger:fire([#evt_expedition_fight{round = Floor, difficulty = Difficulty, is_rank = 0}, #evt_expedition_fight_count{}, #r_evt_expedition_pass{cache = #{difficulty => Difficulty, floor => Floor}}], Role1),
            log:save(join, {NewRole, ?LS("功能玩法"), ?LS("远征")}),
            log:save(task, {NewRole, 1, Difficulty * 100 + Floor, util:fbin(?T("难度~w第~w关"), [Difficulty, Floor]), 95, ?LS("远征"), util:fbin(?T("lev:~w,power:~w"), [Role#role.lev, Role#role.power])}),
            push_base_info(NewRole),
            push_red_point(NewRole),
            {ok, NewRole, RewardItems}
    end;
combat_over(Role = #role{id = RoleId, m_expedition = MExpedition = #m_expedition{guard_id = GuardId, partner_hp = PartnerHp, list = List, employ = EmployL, max_difficulty = MaxDifficulty}}, CombatResult = #combat_result{a_stat_info = ARemainHp, b_stat_info = BRemainHp, hurt_statistics = HurtStatistics}, Combat, {Difficulty, Id, UEmployL, CombatTime, FormationType, BFormationType}) ->
    Now = date:unixtime(),
    case date:is_same_day(CombatTime, Now) of
        true ->
            case lists:keyfind(Id, #expedition_f.id, List) of
                ExpeditionF = #expedition_f{role_id = TarId, partner_hp = TarPartnerHp, items = Items, name = BName, lev = BLev} ->
                    #{floor := Floor} = expedition_data:get_ref(Id),
                    NewTarPartnerHp = merge_target_hp(BRemainHp, TarPartnerHp),
                    NewExpeditionF = ExpeditionF#expedition_f{partner_hp = NewTarPartnerHp},
                    case check_is_all_dead(NewExpeditionF) of
                        true ->
                            #{floor := Floor} = expedition_data:get_ref(Id),
                            NewExpeditionF0 = NewExpeditionF#expedition_f{status = ?expedition_status_finish},
                            NewList = lists:keyreplace(Id, #expedition_f.id, List, NewExpeditionF0),
                            NewEmployL = [{EId, RName, Bid, PLev, Star, BreakLev, Power, util:if_true(lists:member(EId, UEmployL), ?true, Flag), Ext}  || {EId, RName, Bid, PLev, Star, BreakLev, Power, Flag, Ext} <- EmployL],
                            NewPartnerHp = merge_partner_hp(ARemainHp, RoleId, PartnerHp),
                            NewMaxDifficulty = util:if_true(Floor >= ?expedition_max_floor andalso Difficulty > MaxDifficulty, Difficulty, MaxDifficulty),
                            NewMexpedition = MExpedition#m_expedition{guard_id = GuardId + 1, list = NewList, partner_hp = NewPartnerHp, employ = NewEmployL, max_difficulty = NewMaxDifficulty},
                            Role1 = Role#role{m_expedition = NewMexpedition},
                            NewItems = case is_open_holiday(Role) of
                                           1 ->
                                               AddItems = [{ItemId, util:ufloor(Num * 0.1)} ||{ItemId, Num} <- Items, ItemId =:= ?assets_expedition_medal],
                                               item_lib:merge(AddItems, Items);
                                           _ ->
                                               Items
                                       end,
                            {ok, Role2, RewardItems} = drop_lib:gain_combat_drop(Role1, Combat, ?COMBAT_RESULT_WIN, NewItems, ?log_expedition, util:fbin("远征通关难度Id[~w][~w] ", [Difficulty, Id])),
                            Role3 = role_trigger:fire([#evt_expedition_fight{round = Floor, difficulty = Difficulty}, #r_evt_expedition_pass{cache = #{difficulty => Difficulty, floor => Floor}}], Role2),
                            NewRole = pass_exped_new(Role3),
                            LogData = to_log(NewRole, CombatResult, TarId, BName, BLev, FormationType, BFormationType, Difficulty, GuardId, HurtStatistics),
                            expedition_mgr:info({add_log, RoleId, GuardId, LogData}),
                            push_base_info(NewRole),
                            push_red_point(NewRole),
                            expedition_employ:push_partner_info(NewRole),
                            log:save(join, {NewRole, ?LS("功能玩法"), ?LS("远征")}),
                            log:save(task, {NewRole, 1, Difficulty * 100 + Floor, util:fbin(?T("难度~w第~w关"), [Difficulty, Floor]), 95, ?LS("远征"), util:fbin(?T("lev:~w,power:~w"), [Role#role.lev, Role#role.power])}),
                            {ok, NewRole, RewardItems};
                        _ ->
                            NewList = lists:keyreplace(Id, #expedition_f.id, List, NewExpeditionF),
                            NewPartnerHp = merge_partner_hp(ARemainHp, RoleId, PartnerHp),
                            NewMexpedition = MExpedition#m_expedition{list = NewList, partner_hp = NewPartnerHp},
                            NewRole = Role#role{m_expedition = NewMexpedition},
                            LogData = to_log(NewRole, CombatResult, TarId, BName, BLev, FormationType, BFormationType, Difficulty, GuardId, HurtStatistics),
                            expedition_mgr:info({add_log, RoleId, GuardId, LogData}),
                            push_base_info(NewRole),
                            push_red_point(NewRole),
                            expedition_employ:push_partner_info(NewRole),
                            log:save(join, {NewRole, ?LS("功能玩法"), ?LS("远征")}),
                            log:save(task, {NewRole, 2, Difficulty * 100 + Floor, util:fbin(?T("难度~w第~w关"), [Difficulty, Floor]), 95, ?LS("远征"), util:fbin(?T("lev:~w,power:~w"), [Role#role.lev, Role#role.power])}),
                            {ok, NewRole}
                    end;
                _D ->  %% 关卡莫名其妙地消失了
                    ?ERR("【~ts】的远征关卡【~w】消失了",[Role#role.name, Id]),
                    ok
            end;
        _ -> %% 刚好重置过程中挑战
            #{floor := Floor} = expedition_data:get_ref(Id),
            log:save(join, {Role, ?LS("功能玩法"), ?LS("远征")}),
            log:save(task, {Role, 2, Difficulty * 100 + Floor, util:fbin(?T("难度~w第~w关"), [Difficulty, Floor]), 95, ?LS("远征"), util:fbin(?T("lev:~w,power:~w"), [Role#role.lev, Role#role.power])}),
            ok
    end.

%% @doc 合并伙伴血量
merge_partner_hp([], _RoleId, PList) ->
    PList;
merge_partner_hp([#{master_id := RoleId, object_id := PId, hp := Hp, hp_max := HpMax} | T], RoleId, PList) ->
    merge_partner_hp(T, RoleId, lists:keystore(PId, 1, PList, {PId, util:ceil(Hp * 100 / HpMax)}));
merge_partner_hp([#{master_id := MasterId, object_id := PId, hp := Hp, hp_max := HpMax} | T], RoleId, PList) ->
    FPId = {MasterId, PId},
    merge_partner_hp(T, RoleId, lists:keystore(FPId, 1, PList, {FPId, util:ceil(Hp * 100 / HpMax)})).

%% 合并对方血量
merge_target_hp([], PList) ->
    PList;
merge_target_hp([#{object_id := PId, hp := Hp, hp_max := HpMax} | T], PList) ->
    merge_target_hp(T, lists:keystore(PId, 1, PList, {PId, util:ceil(Hp * 100 / HpMax)})).

%% 检查是否都死了
check_is_all_dead(#expedition_f{guards = Guards, partner_hp = PartnerHp, type = ?expedition_type_guard}) ->
    Fun = fun(#expedition_f_pos{id = Id}) ->
                case lists:keyfind(Id, 1, PartnerHp) of
                    {_, 0} -> true;
                    _ -> false
                end
            end,
    lists:all(Fun, Guards);
check_is_all_dead(_) -> false.

%% @doc 领取通关额外奖励
-spec get_ext_reward(#role{}, Id::pos_integer()) -> {ok, #role{}} | {false, binary()}.
get_ext_reward(Role = #role{m_expedition = MExpedition = #m_expedition{list = List}}, Id) ->
    case lists:keyfind(Id, #expedition_f.id, List) of
        Ef = #expedition_f{status = ?expedition_status_start, type = ?expedition_type_box, items = Items} ->
            NewItems = case is_open_holiday(Role) of
                           1 ->
                               AddItems = [{ItemId, util:ufloor(Num * 0.1)} ||{ItemId, Num} <- Items, ItemId =:= ?assets_expedition_medal],
                               item_lib:merge(AddItems, Items);
                           _ ->
                               Items
                       end,
            GL = format:val_to_gain(NewItems, expedition),
            case role_gain:do_notice(Role, GL) of
                {false, #gain{msg = Msg}} ->
                    {false, Msg};
                {ok, Role1} ->
                    NewEf = Ef#expedition_f{status = ?expedition_status_finish},
                    NewList = lists:keystore(Id, #expedition_f.id, List, NewEf),
                    NRole = Role1#role{m_expedition = MExpedition#m_expedition{list = NewList}},
                    log:log_gain(GL, Role, NRole, ?log_expedition, util:fbin("远征阶段奖励id:~w", [Id])),
                    push_base_info(NRole),
                    NewRole = role_trigger:fire(#evt_expedition_open_box{}, NRole),
                    {ok, NewRole}
            end;
        #expedition_f{status = ?expedition_status_finish, type = ?expedition_type_box} ->
            {false, ?T("奖励已领取")};
        _ ->
            {false, ?T("领取条件未达成")}
    end.

%% @doc 获取挑战玩家信息
-spec get_target_info(#role{}, role_id()) -> {ok, tuple()} | {false, binary()}.
get_target_info(Role = #role{m_expedition = #m_expedition{list = RefList}}, Id) ->
    case lists:keyfind(Id, #expedition_f.id, RefList) of
        #expedition_f{role_id = {Rid, SrvId}, name = Name, lev = Lev, face = Face, power = Power, guards = PosInfo, partner_hp = PartnerHp, items = Items, type = ?expedition_type_guard, status = Status} ->
            PList = [{Pos, Bid, PLev, Star, list_util:keyfind(PId, PartnerHp, 100), Ext} || #expedition_f_pos{ext = Ext, pos = Pos, id = PId, bid = Bid, lev = PLev, star = Star} <- PosInfo],
            NewItems = case is_open_holiday(Role) of
                            1 ->
                                AddItems = [{ItemId, util:ufloor(Num * 0.1)} ||{ItemId, Num} <- Items, ItemId =:= ?assets_expedition_medal],
                                item_lib:merge(AddItems, Items);
                            _ ->
                                Items
                        end,
            {ok, {Id, Rid, SrvId, Name, Face, Lev,  Power, PList, NewItems, is_open_holiday(Role), Status}};
        #expedition_f{type = ?expedition_type_box, items = Items, status = Status} ->
            NewItems = case is_open_holiday(Role) of
                           1 ->
                               AddItems = [{ItemId, util:ufloor(Num * 0.1)} ||{ItemId, Num} <- Items, ItemId =:= ?assets_expedition_medal],
                               item_lib:merge(AddItems, Items);
                           _ ->
                               Items
                       end,
            {ok, {Id, 0, <<>>, <<>>, 0, 0,  0, [], NewItems, is_open_holiday(Role), Status}};
        _ ->
            {false, ?T("请先通关前置关卡")}
    end.

%% @doc 获取阵法信息
-spec get_formation(#role{}, pos_integer()) -> tuple().
get_formation(Role = #role{m_expedition = #m_expedition{partner_hp = PList}}, SysType) ->
    #formation_sys{type = FormationType, pos_info = PosInfo, hallows_id = HallowsId} = formation:get_sys_formation(Role, SysType),
    DiePIds = [PId || {PId, 0} <- PList],
    NewPosInfo = [I || I <- PosInfo, not lists:member(I#formation_pos.id, DiePIds)],
    {FormationType, NewPosInfo, HallowsId}.

%% 机器人匹配容错处理（进入这里多数是因为配表漏了战力）
robot_range(Id, _Power, 0, Difficulty) ->
    expedition_data:new_robot({Difficulty, Id, 999999});
robot_range(Id, Power, Num, Difficulty) ->
    case expedition_data:new_robot({Difficulty, Id, Power}) of
        Info = {_, _} -> Info;
        _ -> robot_range(Id, Power + 5000, Num - 1, Difficulty)
    end.

%% 选择难度
-spec choose_difficulty(#role{}, pos_integer()) -> {false, binary()} | {ok, #role{}}.
choose_difficulty(Role = #role{max_power = MaxPower, m_expedition = MExpedition = #m_expedition{max_power = OldMaxPower, difficulty = OldDiff, max_difficulty = MaxDifficulty, last_join_time = LastJoinTime, last_difficulty = {LastDifficulty, LastGuardId}}}, Difficulty) ->
    if
        OldDiff =/= 0 -> {false, ?T("难度已选择")};
        Difficulty > MaxDifficulty + 1 -> {false, ?T("请先通关前置难度")};
        true ->
            case role_misc:check_open_cond(dailyplay_data:get_cond(3), Role) of
                true ->
                    case expedition_data:power_limit(Difficulty) of
                        LimitPower when is_integer(LimitPower) andalso MaxPower >= LimitPower ->
                            Now = date:unixtime(),
                            LastFloorId = pass_floor(LastGuardId),
                            AutoFloorId = max(0, LastFloorId - expedition_data:get_const(regression_level)),
                            AutoId = case date:day_diff(LastJoinTime, Now) =< 1 andalso LastDifficulty =:= Difficulty of  %% 前一天难度和今天一致的时候,自动扫荡
                                         true ->
                                             expedition_data:floor_to_id(AutoFloorId);
                                         _ ->
                                             0
                                     end,
                            NewMaxPower = util:if_true(OldMaxPower =:= 0, MaxPower, OldMaxPower),
                            NRole = Role#role{m_expedition = MExpedition#m_expedition{difficulty = Difficulty, guard_id = AutoId + 1, last_join_time = date:unixtime(), max_power = NewMaxPower}},
                            {NRole1, Reward} = create_exped_new(NRole, Difficulty, AutoId),
                            NewReward = case is_open_holiday(Role) of
                                           1 ->
                                               AddItems = [{ItemId, util:ufloor(Num * 0.1)} ||{ItemId, Num} <- Reward, ItemId =:= ?assets_expedition_medal],
                                               item_lib:merge(AddItems, Reward);
                                           _ ->
                                               Reward
                                       end,
                            NRole2 = case NewReward of
                                         [_ | _] ->
                                             GL = format:val_to_gain(NewReward, auto_expedition),
                                             case role_gain:do(NRole1, GL) of
                                                 {ok, NRoleT} ->
                                                     log:log_gain(GL, Role, NRoleT, ?log_expedition, util:fbin("远征自动扫荡关卡:~w, 难度:~w, id:~w", [AutoFloorId, Difficulty, AutoId])),
                                                     sys_conn:pack_send(24414, {AutoId + 1, AutoFloorId, NewReward}),
                                                     role_trigger:fire([#evt_expedition_fight{round = AutoFloorId, difficulty = Difficulty, count = AutoFloorId}, #evt_expedition_fight_count{count = AutoFloorId}], NRoleT);
                                                 _ ->
                                                     ?ERR("~ts自动扫荡远征获取~w出错~w ~w", [Role#role.name, NewReward, AutoFloorId, AutoId]),
                                                     NRole1
                                             end;
                                         _ ->
                                             NRole1
                                     end,
                            NewRole = pass_exped_new(NRole2),
                            push_base_info(NewRole),
                            {ok, NewRole};
                        _ ->
                            {false, ?T("未达到战力要求")}
                    end;
                _ ->
                    {false, ?T("未达到开启条件")}
            end
    end.

%% @doc 判断是否能跳过战斗
-spec can_skip_combat(#role{}) -> true | {false, binary()}.
can_skip_combat(#role{m_expedition = #m_expedition{difficulty = Difficulty}}) ->
    case Difficulty >= 2 of
        true -> true;
        _ -> {false, util:fbin(?T("只有地狱和困难模式和才能跳过战斗"), [])}
    end.

%% 是否活动期间
is_open_holiday(Role) ->
    case holiday_lib:get_open_holiday(Role, [?hd_7004_rank_expedition, ?hd_97004_rank_expedition, ?hd_997004_rank_expedition]) of
        #holiday{end_time = EndTime} ->
            case EndTime - date:unixtime() - ?day_s > 0 of
                true -> 1;
                _ -> 0
            end;
        _ -> 0
    end.

%% 通过远征ID获取当前通关关卡ID
pass_floor(Id) when Id =< 0 -> 0;
pass_floor(Id) ->
    case expedition_data:id_to_floor(Id) of
        FloorId when is_integer(FloorId)  ->
            FloorId;
        _ ->
            pass_floor(Id - 1)
    end.

to_log(#role{id = RoleId, name = AName, lev = ALev}, #combat_result{action_count = ActionCount, replay_id = ReplayId, a_stat_info = AStatInfo, b_stat_info = BStatInfo, result = ResultT}
        , TarId, BName, BLev, FormationType, BFormationType, Difficulty, GuardId, HurtStatistics) ->
    {APower, APlist, AEndHp} = to_p_list(AStatInfo),
    {BPower, BPlist, BEndHp} = to_p_list(BStatInfo),
    #expedition_replay{
        id = ReplayId
        ,round = ActionCount
        ,ret = ResultT
        ,time = date:unixtime()
        ,difficulty = Difficulty
        ,guard_id = GuardId

        ,a_id = RoleId
        ,a_name = AName
        ,a_lev = ALev
        ,a_power = APower
        ,a_formation_type = FormationType
        ,a_end_hp = AEndHp

        ,b_id = TarId
        ,b_name = BName
        ,b_lev = BLev
        ,b_power = BPower
        ,b_formation_type = BFormationType
        ,b_end_hp = BEndHp

        ,a_plist = APlist
        ,b_plist = BPlist
        ,ext = [{1, HurtStatistics}]
    }.
to_p_list(StatInfo) ->
    Fun = fun(#{pos := Pos, extra_data:= ExtraData, star := Star, power := Power, lev := Lev, object_bid := ObjectBid, hp := Hp, hp_max := HpMax}, {Acc1, Acc2, Acc3, Acc4}) ->
        ReplayP =
            #expedition_replay_partner{
                pos = combat_target:logic_pos(Pos)
                ,bid = ObjectBid
                ,lev = Lev
                ,star = Star
                ,ext = [{?FIGHT_OBJECT_EXTRA_SKIN, list_util:keyfind(?FIGHT_OBJECT_EXTRA_SKIN, ExtraData, 0)}]
            },
        {Acc1+Power, [ReplayP|Acc2], Acc3+Hp, Acc4+HpMax}
     end,
    {AllPower, PList, AllHp, AllMaxHp} = lists:foldl(Fun, {0, [], 0, 0}, StatInfo),
    {AllPower, PList, util:ceil(AllHp*100/AllMaxHp)}.

%% @doc 获取角色日志
-spec get_log(role_id(), pos_integer()) -> #expedition_log{}.
get_log(RoleId, GuardId) ->
    case ets:lookup(expedition_log, {RoleId, GuardId}) of
        [Log] -> Log;
        _ ->
            case dets:lookup(expedition_log, {RoleId, GuardId}) of
                [Log] ->
                    ets:insert(expedition_log, Log),
                    Log;
                [] ->
                    Log = #expedition_log{id = {RoleId, GuardId}},
                    ets:insert(expedition_log, Log),
                    Log
            end
    end.

%% @doc 获取日志详情
-spec push_log_info(#role{}, pos_integer()) -> ok.
push_log_info(#role{id = RoleId}, GuardId) ->
    #expedition_log{list = L} = get_log(RoleId, GuardId),
    PushL = [{ReplayLog, [arena_elite_ver:do_partner_hurt_ver(Data) || Data <- list_util:keyfind(1, Ext, [])]} || ReplayLog = #expedition_replay{ext = Ext} <- L],
    sys_conn:pack_send(24415, {PushL}),
    ok.