%%----------------------------------------------------
% 循环战斗
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(combat_loop).
-export([
    enter/2
    ,push_loop/2
]).
-include("common.hrl").
-include("role.hrl").
-include("combat.hrl").
-include("link.hrl").
-include("formation.hrl").
-include("partner.hrl").
-include("skill.hrl").
-include("role_misc.hrl").
-include("attr.hrl").
-include("dungeon.hrl").
-include("unit.hrl").

%% @doc 进入相应类型战斗
-spec enter(#role{}, pos_integer()) -> {ok, #role{}}.
enter(Role = #role{id = RoleId, pid = RolePid, link = #link{conn_pid = ConnPid}, combat_pid = CombatPid, play_speed = Speed}, CombatType) ->
    ?DEBUG("角色[~ts]请求进入指定类型战斗:~w ~w ~w", [Role#role.name, CombatType, Role#role.combat_type_list, CombatPid]),
    {ok, Role1} = enter_map(Role, CombatType),
    Role2 = combat_type_update(Role1, Role#role.ui_combat_type), 
    NRole = combat_type_update(Role2, CombatType), 
    case combat_lib:combat_pid(Role, CombatType) of
        {CombatType1, CombatPid} ->
            sys_conn:pack_send(20060, {CombatType1, 1}),
            ?DEBUG("角色[~ts]请求进入指定类型战斗:~w ~w", [Role#role.name, CombatType, Role#role.combat_type_list]),
            {ok, NRole};
        {CombatType1, NewCombatPid} ->
            combat:quit_watch_combat(Role),
            sys_conn:pack_send(20060, {CombatType1, 1}),
            combat:watch_combat(NewCombatPid, RoleId, RolePid,ConnPid,Speed),
            ?DEBUG("角色[~ts]请求进入指定类型战斗:~w ~w", [Role#role.name, CombatType, Role#role.combat_type_list]),
            {ok, NRole};
        false ->
            ?DEBUG("角色[~ts]请求进入指定类型战斗:~w ~w", [Role#role.name, CombatType, Role#role.combat_type_list]),
            combat:quit_watch_combat(Role),
            do_enter(NRole, CombatType) 
    end.
do_enter(Role = #role{m_dungeon = #m_dungeon{dun_id = 0, list = []}}, CombatType = ?COMBAT_TYPE_CHAPTER) ->
    {ok, NRole} = dungeon:make(Role),
    do_enter(NRole, CombatType);
do_enter(Role, CombatType = ?COMBAT_TYPE_CHAPTER) ->
    sys_conn:pack_send(20060, {CombatType, 2}),
    push_loop(Role, CombatType),
    {ok, Role};
do_enter(Role = #role{misc = Misc}, CombatType) ->
    sys_conn:pack_send(20060, {CombatType, 0}),
    {ok, Role#role{combat_pid = 0, misc = Misc#role_misc{combat_watch_pid = 0}}}.

%% @doc 进入地图处理
enter_map(Role = #role{ui_combat_type = CombatType}, CombatType) ->
    {ok, Role};
enter_map(Role, CombatType = ?COMBAT_TYPE_ADVENTURE) ->
    adventure:enter_map(Role#role{ui_combat_type = CombatType}, normal);
enter_map(Role, CombatType = ?COMBAT_TYPE_ENDLESS) ->
    endless:push_select_buff_list(Role),
    {ok, Role#role{ui_combat_type = CombatType}};
enter_map(Role, CombatType) ->
    {ok, Role#role{ui_combat_type = CombatType}}.

%% @doc UI战场类型变化
combat_type_update(Role, ?COMBAT_TYPE_ZS_WAR) ->
    zs_war:sync_ui_status(Role),
    Role;
combat_type_update(Role, _CombatType) -> Role.

%% @doc 推送自动战斗信息
-spec push_loop(#role{}, pos_integer()) -> ok.
push_loop(Role = #role{platform = <<"verifyios">>}, CombatType = ?COMBAT_TYPE_CHAPTER) ->
    DunId = util:get(rand_dun_id, util:rand_list(dungeon_data:list({1, 1}))),
    put(rand_dun_id, DunId),
    #dungeon_data{hook_unit_id = HookUnitId} = dungeon_data:get(DunId),
    {_FormationType, _FormationLev, FightPos, _FormationArgs} = formation_lib:combat_formation_info(Role),
    PartnerInfo = gen_partner_(FightPos, Role, []),
    {BFormationType, MonList} = gen_unit(HookUnitId),
    ?DEBUG("====~w", [{CombatType, HookUnitId, PartnerInfo, MonList}]),
    sys_conn:pack_send(20061, {CombatType, HookUnitId, PartnerInfo, MonList, DunId, BFormationType});
push_loop(Role = #role{m_dungeon = #m_dungeon{dun_id = DunId}}, CombatType = ?COMBAT_TYPE_CHAPTER) ->
    #dungeon_data{hook_unit_id = HookUnitId} = dungeon_data:get(DunId),
    {_FormationType, _FormationLev, FightPos, _FormationArgs} = formation_lib:combat_formation_info(Role),
    PartnerInfo = gen_partner_(FightPos, Role, []),
    {BFormationType, MonList} = gen_unit(HookUnitId),
    ?DEBUG("====~w", [{CombatType, HookUnitId, PartnerInfo, MonList}]),
    sys_conn:pack_send(20061, {CombatType, HookUnitId, PartnerInfo, MonList, DunId, BFormationType}).

gen_partner_([], _Role, L) ->
    L;
gen_partner_([#formation_fight_info{fight_pos = Pos, id = PId} | T], Role, L) ->
    case partner_lib:get_partner(Role, PId) of 
        false ->
            gen_partner_(T, Role, L);
        #partner{bid = Bid, lev = PLev, star = Star, quality = Quality, all_attr = AllAttr, use_skin = UseSkin} ->
            #attr{speed = Speed, hp_max = HpMax, crit_rate = _Crit} = AllAttr,
            #partner_base_data{hook_skills = HookSkills} = partner_data:get_base(Bid),
            AllSkills = HookSkills ++ [?NORMAL_SKILL_ID],
            SkillInfo = gen_skill_(AllSkills, AllAttr, []),
            Crit = 0,
            Data = {Pos, Speed, Bid, PLev, Star, Quality, HpMax * 100, Crit, SkillInfo, UseSkin},
            gen_partner_(T, Role, [Data | L]) 
    end;
gen_partner_([_ | T], Role, L) ->
    gen_partner_(T, Role, L).

gen_skill_([], _Attr, List) ->
    List;
gen_skill_([?NORMAL_SKILL_ID], _Attr, List = [_ | _]) ->
    List;
gen_skill_([SkillId | T], Attr = #attr{atk = Atk}, List) ->
    case skill_data:get_skill(SkillId) of 
        #skill_data{type = active_skill, is_normal_skill = 1, effect_list = EffList} ->
            Fun = fun(EffId) ->
                  case skill_data:get_effect(EffId) of
                      #effect_data{effect_type = hurt, target_num = TNum, condition = none} ->
                          {true, {EffId, TNum, round(Atk * 1.4), round(Atk * 1.6)}};
                      _ ->
                          false 
                  end
            end,
            case lists:filtermap(Fun, EffList) of 
                EffInfo = [{_, 1, _, _}] ->
                    gen_skill_(T, Attr, [{SkillId, EffInfo, 100} | List]);
                _ ->
                    gen_skill_(T, Attr, List)
            end;
        _ ->
            gen_skill_(T, Attr, List)
    end.

gen_unit(UnitId) ->
    #unit_data{formation = {FormationType, _FormationLev}} = unit_data:get(UnitId),
    MonList = case unit_data:get_multi_wave(UnitId) of
        [] -> case gen_unit_(UnitId, FormationType) of
                  false -> [];
                  {true, FOList} -> [FOList]
              end;
        UnitIds ->
            lists:filtermap(fun(Id) -> gen_unit_(Id, FormationType) end, UnitIds)
    end,
    {FormationType, MonList}.

gen_unit_(UnitId, FormationType) ->
    case unit_data:get_monsters(UnitId) of
        undefined ->
            ?ERR("get monsters error ~w", [UnitId]),
            false;
        Monsters ->
            Pos1 = list_util:zip(lists:seq(1, length(Monsters)),  Monsters),
            {true, {[gen_unit_fighter_(MonBid, Pos, FormationType) ||{Pos, MonBid} <- Pos1, MonBid > 0]}}
    end.

gen_unit_fighter_(MonBid, Pos, FormationType) ->
    #formation_data{pos = FightPosList} = formation_data:get_formation(FormationType),
    FightPos = list_util:keyfind(Pos, FightPosList),
    Attr = #attr{hp_max = _HpMax, speed = Speed, crit_rate = _Crit} = unit_data:get_attr(MonBid),
    HpMax = 10,
    SkillIds = unit_data:get_active_skills(MonBid) ++ [?NORMAL_SKILL_ID],
    SkillInfo = gen_skill_(SkillIds, Attr#attr{atk = 1}, []),
    Crit = 0,
    {FightPos, MonBid, Speed, HpMax, Crit, SkillInfo}.
