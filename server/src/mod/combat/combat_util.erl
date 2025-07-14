-module(combat_util).

-export([prepare/3, prepare_next_wave/2, is_combat_end/1, a_fight_object_p/0, b_fight_object_p/0, order_list_p/0,
    is_current_wave_end/0, is_current_wave_action_end/0]).

-export([order_objects/0, inc_action_count/0, get_order_list/0]).

-export([use_active_skill/3, use_active_skill/4, use_active_skill/5, pop_skill_plays/0,
    save_effect_play/1, next_order/0, change_skill_cd/3, normal_skill_id/1, auto_select_skill/2, object_buffs/0,
    skill_id_of_group/2, save_skill_cd/4]).

-export([is_all_ready/1, take_ready/2, is_all_play_over/1, play_over/2, reset_play/1, quit_combat/2,
    is_auto/2, is_offline/2, change_offline_state/3, is_all_offline/1, 
    load_map/2, is_map_all_load/1, reset_is_ready/1]).

-export([all_objects/0, alive_objects/0, alive_objects/1, is_dead/1, a_objects/0, b_objects/0, distance/1]).

-export([object_type/1, pos/1, owner_id/1, owner_srv_id/1, calc_attr/1, skill_order_ids/1, next_skill_order_ids/1, combat_round/1]).

-export([trigger_passive_skill/2, trigger_passive_skill/3, trigger_passive_skill/4, trigger_passive_skill/5, random_one_active_skill/1, skill_cd_changed_notify/1,
    is_trigger_use_skill_when_dead/1, add_balance_attr/1, set_combat_group/2]).

-export([skill_cd_limit/3, check_skill_target/3, check_action_state/3, pos_distance_when_next_wave/0, revive_group_a/0, to_fight_object_p/2, has_passive_skill/2]).

-export([check_select_new_skill/1]).

-export([need_enter_combat/1, group/1, enemy_group/1, calc_formation_attr/2]).
-export([lookup/2]).
-export([is_hallows/1, is_ignore_buff/2]).
-export([calc_sprite_cd/0]).
-export([passive_skill_gen_attr/1]).
-export([special_cond_revive/1, is_hurt_skill/1]).
-export([sys_objects/0, sys_objects/1]).

-include("common.hrl").
-include("combat.hrl").
-include("attr.hrl").
-include("skill.hrl").
-include("role.hrl").


%% 查看战斗进程进程字典的数据

lookup(CombatPid, Key) when is_pid(CombatPid) ->
    {dictionary, AllData} = process_info(CombatPid, dictionary),
    proplists:get_value(Key, AllData);
lookup(Rid, Key) when is_integer(Rid) ->
    case role_query:pid(by_id, Rid, sys_lib:srv_id()) of
        {ok, Pid} ->
            case role:apply(sync, Pid, {fun(Role) -> {ok, Role#role.combat_pid} end}) of
                CombatPid when is_pid(CombatPid) ->
                    lookup(CombatPid, Key);
                _ -> not_found
            end;
        _ -> not_found
    end.


%% @doc 战斗初始化
-spec prepare(#combat{}, [#fight_object{}], [#fight_object{}]) -> any().

prepare(Combat = #combat{type = CombatType, formation = Formation, attack_power = AttackPower, defend_power = DefendPower}, AttackList, DefendList) ->
    combat_dict:set_power(?COMBAT_GROUP_A, AttackPower),
    combat_dict:set_power(?COMBAT_GROUP_B, DefendPower),
    {_, AFormationType, AFormationLev} = list_util:keyfind(?COMBAT_GROUP_A, 1, Formation, {1, 1, 1}),
    combat_dict:set_formation(?COMBAT_GROUP_A, {AFormationType, AFormationLev}),
    {_, BFormationType, BFormationLev} = list_util:keyfind(?COMBAT_GROUP_B, 1, Formation, {1, 1, 1}),
    combat_dict:set_formation(?COMBAT_GROUP_B, {BFormationType, BFormationLev}),
    combat_dict:save_combat_type(CombatType),
    AllA = init_a_pos(Combat, AttackList),
    AllB = init_b_pos(Combat, DefendList),
    combat_dict:save_all_a(AllA),
    combat_dict:save_all_b(AllB),
    ALev = lists:sum([Lev || #fight_object{lev = Lev} <- AttackList]) / length(AllA),
    BLev = lists:sum([Lev || #fight_object{lev = Lev} <- DefendList]) / length(AllB),
    IsMon = lists:keymember(?FIGHT_TYPE_MON, #fight_object.object_type, DefendList),
    combat_dict:save_avg_lev(?COMBAT_GROUP_A, ALev),
    combat_dict:save_avg_lev(?COMBAT_GROUP_B, BLev),
    ?COMBAT_INFO("====is_mod:~w a_avg_lev:~w b_avg_lev:~w a_power:~w b_power:~w", [IsMon, ALev, BLev, AttackPower, DefendPower]),
%%    case IsMon andalso AttackPower > DefendPower andalso DefendPower > 0 of
%%        true ->
%%            ?COMBAT_INFO("玩家战力压制条件成立"),
%%            combat_dict:set_damage_deepened(?COMBAT_GROUP_A, 50),
%%            combat_dict:set_damage_reduction(?COMBAT_GROUP_A, 50);
%%        _ -> pass
%%    end,
%%    case BLev - ALev of
%%        DiffLev when DiffLev > 0 andalso ALev > 15 andalso IsMon =:= true ->
%%            combat_dict:set_suppress(util:if_true(DiffLev >= 5, 2, 1)),
%%            combat_dict:set_damage_deepened(?COMBAT_GROUP_B, min(300, DiffLev * 30)),
%%            combat_dict:set_damage_reduction(?COMBAT_GROUP_B, min(300, DiffLev * 10)),
%%            combat_dict:set_effect_hit(?COMBAT_GROUP_B, min(300, DiffLev * 10)),
%%            combat_dict:set_effect_dodge(?COMBAT_GROUP_B, min(300, DiffLev * 30));
%%        _ -> pass
%%    end,
    init_bless_ally_pos(),
    ok.

prepare_next_wave(Combat = #combat{type = CombatType}, DefendList) ->
    process_object_when_next_wave(CombatType),

    combat_dict:clean_next_pos(),
    combat_dict:clean_wave_action_count(),

    AllB = reset_b_pos(Combat, DefendList),
    combat_dict:save_all_b(AllB),
    ok.

revive_group_a() ->
    [begin
         Object = combat_dict:object(Pos),
         NewO = Object#fight_object{hp = Object#fight_object.hp_max},
         combat_dict:clean_skill_cd(Pos),
         combat_dict:save_object(NewO)
     end || Pos <- combat_dict:all_a()].

%% @doc 设置所属组
set_combat_group(Combat, [CombatRole = #combat_role{is_auto = IsAuto}]) ->
    case need_enter_combat(Combat) of
        true ->
            [CombatRole#combat_role{group = ?COMBAT_GROUP_A, is_auto = is_combat_type_auto(Combat, IsAuto)}];
        false ->
            [CombatRole#combat_role{is_offline = true, group = ?COMBAT_GROUP_A, is_auto = is_combat_type_auto(Combat, IsAuto)}]
    end;
set_combat_group(Combat, [CombatRoleA = #combat_role{is_auto = IsAAuto}, CombatRoleB = #combat_role{is_auto = IsBAuto}]) ->
    case need_enter_combat(Combat) of
        true ->
            [CombatRoleA#combat_role{group = ?COMBAT_GROUP_A, is_auto = is_combat_type_auto(Combat, IsAAuto)}
                , CombatRoleB#combat_role{group = ?COMBAT_GROUP_B, is_auto = is_combat_type_auto(Combat, IsBAuto)}];
        false ->
            [CombatRoleA#combat_role{is_offline = true, group = ?COMBAT_GROUP_A, is_auto = is_combat_type_auto(Combat, IsAAuto)},
                CombatRoleB#combat_role{is_offline = true, group = ?COMBAT_GROUP_B, is_auto = is_combat_type_auto(Combat, IsBAuto)}]
    end.

%% 是否需要进入战斗判断
need_enter_combat(#combat{is_robot = 1}) -> false;
need_enter_combat(#combat{type = CombatType}) -> 
    need_enter_combat(CombatType);
need_enter_combat(CombatType) ->
    combat_type_data:need_enter_combat(CombatType).

is_combat_type_auto(_, _IsAuto) ->
    true.

%% @doc 累计回合次数
inc_action_count() ->
    combat_dict:inc_action_count(),
    combat_dict:incr_wave_action_count(),
    Round = combat_dict:action_count(),
    WaveRound = combat_dict:wave_action_count(),
    Objects = [combat_dict:object(?A_GROUP_SPRITE_POS), combat_dict:object(?B_GROUP_SPRITE_POS), combat_dict:object(?A_GROUP_HALLOWS_POS), combat_dict:object(?B_GROUP_HALLOWS_POS) | all_objects()],
    [combat_dict:save_object(O#fight_object{round = Round, wave_round = WaveRound}) || O = #fight_object{} <- Objects].

%% @doc 获取出手列表
get_order_list() ->
    APower = combat_dict:get_power(?COMBAT_GROUP_A),
    BPower = combat_dict:get_power(?COMBAT_GROUP_B),
%%    SpriteOrders =
%%    case {combat_dict:object(?A_GROUP_SPRITE_POS), combat_dict:object(?B_GROUP_SPRITE_POS)} of
%%        {#fight_object{fight_attr = #attr{speed = ASSpeed}}, #fight_object{fight_attr = #attr{speed = BSSpeed}}} when {ASSpeed, APower} >= {BSSpeed, BPower} ->
%%            [?A_GROUP_SPRITE_POS, ?B_GROUP_SPRITE_POS];
%%        {#fight_object{}, #fight_object{}} ->
%%            [?B_GROUP_SPRITE_POS, ?A_GROUP_SPRITE_POS];
%%        {#fight_object{}, _} ->
%%            [?A_GROUP_SPRITE_POS];
%%        {_, #fight_object{}} ->
%%            [?B_GROUP_SPRITE_POS];
%%        _ -> []
%%    end,
    case {get_order_hallows(?COMBAT_GROUP_A, ?A_GROUP_HALLOWS_POS), get_order_hallows(?COMBAT_GROUP_B, ?B_GROUP_HALLOWS_POS)} of
        {#fight_object{fight_attr = #attr{speed = ASpeed}}, #fight_object{fight_attr = #attr{speed = BSpeed}}} when {ASpeed, APower} >= {BSpeed, BPower} ->
            [?A_GROUP_HALLOWS_POS, ?B_GROUP_HALLOWS_POS | combat_dict:order_list()];
        {#fight_object{}, #fight_object{}} ->
            [?B_GROUP_HALLOWS_POS, ?A_GROUP_HALLOWS_POS | combat_dict:order_list()];
        {#fight_object{}, _} ->
            [?A_GROUP_HALLOWS_POS | combat_dict:order_list()];
        {_, #fight_object{}} ->
            [?B_GROUP_HALLOWS_POS | combat_dict:order_list()];
        _ -> combat_dict:order_list()
    end.

%% 获取可出手圣器
get_order_hallows(Group, Pos) ->
    case combat_dict:get_hallows_round(Group) >= ?HALLOWS_ACTION_ROUND of
        true -> 
            combat_dict:init_hallows_round(Group),
            combat_dict:object(Pos);
        _ -> null 
    end.

%% @doc 排序对象
order_objects() ->
    Objects = all_objects(),
    Objects1 = [calc_attr(O) || O <- Objects],
    Objects2 = sort_order(Objects1),
    [?COMBAT_INFO("order_objects pos=~w base_id=~w speed=~w", [Pos, BaseId, Speed]) || #fight_object{pos = Pos, object_bid = BaseId, fight_attr = #attr{speed = Speed}} <- Objects2],
    combat_dict:save_order_list([Object#fight_object.pos||Object <- Objects2]).

order_list_p() ->
    [to_combat_order_p(Pos) || Pos <- combat_dict:order_list()].

pos_distance_when_next_wave() ->
    [{A, 0, ?COMBAT_GROUP_A} || A <- combat_dict:all_a()] ++
        [{B, 0, ?COMBAT_GROUP_B} || B <- combat_dict:all_b()].

%% @doc 准备
-spec take_ready(RId::{integer(), binary()}, #combat{}) -> #combat{}.

take_ready(RId, Combat = #combat{combat_roles = CombatRoles}) ->
    Combat1 = case lists:keyfind(RId, #combat_role.id, CombatRoles) of
        false ->
            ?ERR("take ready error ~w", [RId]),
            Combat;
        CRole = #combat_role{is_ready = false} ->
            CRole1 = CRole#combat_role{is_ready = true},
            Combat#combat{combat_roles = lists:keyreplace(RId, #combat_role.id, CombatRoles,CRole1)};
        _Other ->
            Combat
    end,
    Combat1.


load_map(Rid, Combat = #combat{combat_roles = CombatRoles}) ->
    Combat1 = case lists:keyfind(Rid, #combat_role.id, CombatRoles) of
                  false ->
                      ?ERR("load map error ~w", [Rid]),
                      Combat;
                  CRole = #combat_role{is_load_map_finish = false} ->
                      CRole1 = CRole#combat_role{is_load_map_finish = true},
                      Combat#combat{combat_roles = lists:keyreplace(Rid, #combat_role.id, CombatRoles,CRole1)};
                  _Other ->
                      Combat
              end,
    Combat1.

is_map_all_load(#combat{combat_roles = CombatRoles}) ->
    lists:all(fun(#combat_role{is_offline = IsOffline, is_load_map_finish = IsLoad}) ->
                    case IsOffline of
                        true -> true;
                        false -> IsLoad
                    end
              end, CombatRoles).

%% @doc 客户端播放完
-spec play_over(RId::{integer(), binary()}, #combat{}) -> #combat{}.

play_over(Rid, Combat = #combat{combat_roles = CombatRoles}) ->
    case lists:keyfind(Rid, #combat_role.id, CombatRoles) of
        false ->
            ?ERR("play over error ~w", [Rid]),
            Combat;
        CRole = #combat_role{is_play_over = false} ->
            CRole1 = CRole#combat_role{is_play_over = true},
            Combat#combat{combat_roles = lists:keyreplace(Rid, #combat_role.id, CombatRoles, CRole1)};
        _Other ->
            Combat
    end.



is_all_ready(#combat{combat_roles = CombatRoles}) ->
    lists:all(fun is_ready/1, CombatRoles).

reset_is_ready(Combat = #combat{combat_roles = CombatRoles}) ->
    NewRoles = [reset_is_ready_(R) || R <- CombatRoles],
    Combat#combat{combat_roles = NewRoles}.

%% @doc 将客户端的播放状态重置成 false， 未播放完

reset_play(Combat = #combat{combat_roles = CombatRoles}) ->
    NewRoles = [reset_play_(R) || R <- CombatRoles],
    Combat#combat{combat_roles = NewRoles}.

is_all_play_over(#combat{combat_roles = CombatRoles}) ->
    lists:all(fun is_play_over/1, CombatRoles).

is_all_offline(#combat{combat_roles = CombatRoles}) ->
    lists:all(fun is_offline/1, CombatRoles).

%% @doc 退出战斗, 返回战斗结果
-spec quit_combat(RId::{integer(), binary()}, #combat{}) -> {false, binary()}| b_win | a_win.

quit_combat(Rid, Combat = #combat{combat_roles = CombatRoles}) ->
    case can_quit_combat(Combat) of
        true ->
            case lists:keyfind(Rid, #combat_role.id, CombatRoles) of
                false ->
                    {false, <<>>};
                #combat_role{group = ?COMBAT_GROUP_A} ->
                    b_win;
                #combat_role{group = ?COMBAT_GROUP_B} ->
                    a_win
            end;
        {false, Msg} ->
            {false, Msg}
    end.

%% @doc 切换掉线状态
change_offline_state(Rid, IsOffline, Combat = #combat{combat_roles = CombatRoles}) ->
    case lists:keyfind(Rid, #combat_role.id, CombatRoles) of
        false ->
            Combat;
        CRole ->
            CRole1 = CRole#combat_role{is_offline = IsOffline},
            Combat#combat{combat_roles = lists:keyreplace(Rid, #combat_role.id, CombatRoles, CRole1)}
    end.

%% @doc 判断战斗是否结束
is_combat_end(#combat{multi_wave_defend = Defends, wave = Wave, target_role_name = TarName}) ->
    case is_current_wave_end() of
        {true, a_win} ->
            %% 判断是否有下波怪
            case length(Defends) of
                L when L > Wave ->
                    NewWave = Wave + 1,
                    {false, next_wave, NewWave, lists:nth(NewWave, Defends), combat_dict:get_formation(?COMBAT_GROUP_B), TarName};
                _ ->
                    {true, a_win}
            end;
        Other -> Other
    end.

is_current_wave_end() ->
    case is_a_all_dead() of
        true -> {true, b_win};
        false ->
            case is_b_lose() of
                true -> {true, a_win};
                false ->
                    case is_reach_action_count_limit() of
                        true -> {true, draw};
                        false -> false
                    end
            end
    end.

is_current_wave_action_end() ->
    case is_a_all_dead() of
        true -> {true, b_win};
        false ->
            case is_b_lose() of
                true -> {true, a_win};
                false ->
                    case is_reach_wave_action_count_limit() of
                        true -> {true, draw};
                        false -> false
                    end
            end
    end.

%% @doc 战斗单位自动选技能
-spec auto_select_skill(Actor::integer(), integer()) -> {true, Target::integer(), SkillId ::integer()} | {false, continue}.

auto_select_skill(Actor, FocusTarget) ->
    combat_ai:select_skill_by_ai(combat_dict:object(Actor), FocusTarget).


%% @doc 战斗单位使用技能, 技能分为主动技能和被动技能，被动技能有被动触发条件，通过trigger_passive_skill 来调用
%% 技能的结果是由技能效果决定的， 技能效果分为主动效果和被动效果，被动效果是需要满足特定的触发条件才能触发
%% BASE_DATA 是伤害系数，连击的伤害系数不是 100%

use_active_skill(Actor, Target, SkillId) ->
    use_active_skill(Actor, Target, SkillId, not_trigger, ?BASE_DATA).

use_active_skill(Actor, Target, SkillId, IsTriggered) ->
    use_active_skill(Actor, Target, SkillId, IsTriggered, ?BASE_DATA).


%% @doc 目标或技能为0的时候，服务端会重新选技能和目标(AI), HurtPer 为 伤害比例，是千分比, 默认都是 1000
use_active_skill(ActorPos, TargetPos0, SkillId0, IsTriggered, HurtPer) when is_integer(HurtPer) ->
    use_active_skill(ActorPos, TargetPos0, SkillId0, IsTriggered, #{per => HurtPer});
use_active_skill(ActorPos, TargetPos0, SkillId0, IsTriggered, MapArgs) ->
    %% 主动技能会初始化一个新的skill_play
    AO = #fight_object{object_bid = Id, round = Round, extra_data = ExtraData} = combat_dict:object(ActorPos),
    #skill_data{bid = SkillId, cd = Cd, effect_list = EffectIds, count = Count} = fetch_skill(AO, SkillId0, active_skill),
    ?COMBAT_INFO("use active skill ~w,~w,~w=>~w,~w",[ActorPos, TargetPos0, SkillId0, SkillId, IsTriggered]),
    init_when_use_skill(ActorPos, TargetPos0, SkillId, MapArgs),


    case IsTriggered of
        not_trigger ->
            combat_dict:set_round_var({round_action_pos, ActorPos}, ?true),
            combat_dict:clean_use_skill_count();
        is_triggered ->
            pass
    end,

    %% 判断有没有魅惑
    Result = trigger_passive_skill(TargetPos0, when_is_target),
    TargetPos = case list_util:keyfind(target_after_charm, Result) of
        undefined -> TargetPos0;
        TargetAfterCharm -> TargetAfterCharm
    end,

    trigger_passive_skill(ActorPos, TargetPos, before_use_skill),

    %% 触发的技能不计算Cd
    case IsTriggered of
        not_trigger ->
            save_skill_cd(ActorPos, SkillId, Round, max(0, Cd - 1)),
            skill_cd_changed_notify(ActorPos);
        is_triggered->
            ok
    end,

    %% 初始化技能的主动被动效果
    {PassiveEffectIds, ActiveEffectIds} = combat_effect:split_effect(EffectIds),

    save_passive_effect(ActorPos, PassiveEffectIds),

    %% 有些效果需要预先处理，比如 change_effect_id
    combat_dict:clean_skill_target(),
    EffectList0 = [combat_effect:pre_process_effect(ActorPos, EId) || EId <- ActiveEffectIds],

    %% 技能里面有配置技能效果的次数
    EffectList1 = lists:flatten(lists:duplicate(Count, EffectList0)),

    %% 神器技能伤害关联了神器精炼等级（这里存储进进程字典，技能效果处理完后清除）
    HallowsRefine = list_util:keyfind(?FIGHT_OBJECT_EXTRA_HALLOWS_REFINE, ExtraData, 0),
    combat_dict:save_hallow_refine_dps(ActorPos, hallows_refine_data:get_add_dps({Id, HallowsRefine})),

    %% 开始处理每一个效果，返回效果的结果。每个效果的目标单独算
    SkillResult = lists:foldl(fun(E, R) ->
        EffectResult0 = combat_effect:process_skill_effect(ActorPos, TargetPos, E, by_active, IsTriggered, SkillId),
        merge_effect_result(R, EffectResult0)
    end, [], EffectList1),
    combat_dict:clean_hallow_refine_dps(),
    combat_dict:clean_hp_to_all_average(),

    ?COMBAT_INFO("skill result ~w   TargetPos~w   TargetPos0~w,~n",[SkillResult, TargetPos, TargetPos0]),
    EffectBids = [EId || #effect_data{bid = EId} <- EffectList1],
    IsHurtSkill = has_effect_type(EffectBids, hurt),

    case IsTriggered of
        not_trigger ->
            combat_buff:clear_buff_by_use_skill(combat_dict:object(ActorPos), SkillId, IsHurtSkill),
            case lists:keymember(is_crit, 1, SkillResult) of
                true ->
                    trigger_passive_skill(ActorPos, TargetPos, after_crit_before_dead, SkillId);
                _ -> pass
            end;
        _ ->
            skip
    end,

    %% 处理被动触发条件
    trigger_passive_skill_after(ActorPos, TargetPos, SkillResult, IsTriggered, SkillId),

    %% 反噬(技能有伤害效果才计算)
    case [EffTypeT || #effect_data{effect_type = EffTypeT} <- EffectList1, EffTypeT == hurt] of
        [_|_] -> combat_buff:calc_other_atk(ActorPos, hurt_type_skill(SkillId));
        _ -> skip
    end,
    %%
    case skill_lib:skill_cd(SkillId) of
        0 -> ok;
        _Cd ->
            [trigger_passive_skill(EPos, ActorPos, after_enemy_use_cd_skill) || EPos <- combat_target:all_alive_enemy(ActorPos)]
    end,

    case IsTriggered of
        not_trigger ->
            %% 处理治疗技能和伤害技能放最后
            case IsHurtSkill of
                true ->
                    combat_dict:save_continue_attack_skill({TargetPos, SkillId}),
                    trigger_passive_skill(ActorPos, TargetPos, after_use_hurt_skill, SkillId);
                false -> pass
            end,
            case lists:keymember(is_crit, 1, SkillResult) of 
                true ->
                    trigger_passive_skill(ActorPos, TargetPos, after_crit, SkillId);
                _ -> pass 
            end,
            case has_effect_type(EffectBids, revive) orelse has_effect_type(EffectBids, add_hp) of
                true ->
                    trigger_passive_skill(ActorPos, TargetPos, after_use_revive_or_cure_skill);
                false -> pass
            end,
            case has_effect_type(EffectBids, add_hp) of
                true ->
                    trigger_passive_skill(ActorPos, TargetPos, after_use_cure_skill);
                false -> pass
            end,
            case combat_dict:pop_get_speed_pos_list() of 
                GetSpeedPos = [SpeedPos | _] -> 
                    [combat_util:trigger_passive_skill(AllyPos, AllyPos, when_ally_get_speed) || AllyPos <- combat_target:all_alive_ally(SpeedPos), [AllyPos] =/= GetSpeedPos];
                _ -> skip 
            end,
            trigger_passive_skill(ActorPos, ActorPos, after_use_active_skill);
        is_triggered ->
            pass
    end,

    case IsHurtSkill andalso lists:keyfind(is_crit, 1, SkillResult) =/= false of
        true ->
            [combat_util:trigger_passive_skill(AllyPos, ActorPos, after_ally_crit) || AllyPos <- combat_target:all_alive_ally(ActorPos)];
        _ ->
            pass
    end,
    case lists:keyfind(be_hurt, 1, SkillResult) of 
        {be_hurt, BeHurtList} ->
            [combat_util:trigger_passive_skill(Pos2, ActorPos, after_be_hurt) || Pos2 <- BeHurtList];
        _ -> pass 
    end,
    [trigger_passive_skill(Pos, Pos, after_play_all) || Pos <- combat_dict:all(), not is_dead(Pos)],

    combat_dict:clean_temporary_add_hit(),
    combat_dict:clean_other_num_hurt_per(),

    combat_dict:clean_over_hp_to_shield(),

    combat_dict:clean_impute_buff_list(),

    case IsTriggered of
        not_trigger ->
            ok;
%%            [trigger_passive_skill(EPos, ActorPos, after_enemy_use_skill) || EPos <- combat_target:all_alive_enemy(ActorPos)];
        _ -> skip
    end,

    %% 这个是触发出来的使用技能，在技能流程走完之后，在执行
    UseSkillsAfter = combat_dict:use_skill_when_trigger(),
    case UseSkillsAfter of
        [] -> ok;
        _ -> combat_dict:inc_skill_order()
    end,
    save_passive_effect(ActorPos, []),

    DeadList = list_util:keyfind(is_dead, SkillResult, []),
    case IsTriggered of
        not_trigger ->
            KNum = length([{D, K}|| {D, K} <- DeadList, K == ActorPos]),
            combat_dict:save_who_use_skill({ActorPos, KNum});
%%            put(who_use_skill, {ActorPos, KNum});
        _ ->
            case combat_dict:get_who_use_skill() of
                {Pos, Num} ->
                    KNum = length([{D, K}|| {D, K} <- DeadList, K == Pos]),
                    combat_dict:save_who_use_skill({Pos, Num + KNum});
                _ -> skip
            end
    end,
    [use_active_skill(A, T, SId, is_triggered, Arg) || {A, T, SId, Arg} <- UseSkillsAfter, is_can_action(A)],
    [[combat_util:trigger_passive_skill(OPos, after_all_ally_kill_enemy) || OPos <- combat_target:all_alive_enemy_object(Pos)] || Pos <- combat_dict:pop_death_mark_deads()],
    case IsTriggered of
        not_trigger ->
            do_after_use_all_skill();
        _ -> skip
    end,
    ok.

%% 在使用完所有技能后处理 部分技能/效果需要在物连/法连使用后处理
do_after_use_all_skill() ->
    case combat_dict:pop_who_use_skill() of
        {Pos, NumT} ->
            case combat_target:is_a(Pos) of
                true -> combat_dict:put_a_kill_info(NumT);
                _ -> combat_dict:put_b_kill_info(NumT)
            end;
        _ -> skip
    end,
    case combat_dict:pop_del_all_group_buff() of
        {OrderIdT, SkillIdT, APosT, TPosT, EffectBidT, BuffGroupT} ->
            TO = combat_dict:object(TPosT),
            IsDead = is_dead(TO),
            case combat_buff:reduce_buff_by_group_all(TO, BuffGroupT) of
%%                BuffPlays = [_|_] when IsDead == false ->
                BuffPlays = [_|_] ->
                    combat_effect:save_buff_play(OrderIdT, SkillIdT, APosT, TPosT, EffectBidT, BuffPlays);
                _ -> pass
            end;
        _ ->
            skip
    end.

is_hallows(?A_GROUP_HALLOWS_POS) -> true;
is_hallows(?B_GROUP_HALLOWS_POS) -> true;
is_hallows(_) -> false.

is_can_action(Pos) ->
    Object = combat_dict:object(Pos),
    not is_dead(Object) andalso not combat_buff:has_dizzy_not_weak(Object) andalso not combat_buff:has_sleep(Object).

merge_effect_result(OriginResult, []) -> OriginResult;
merge_effect_result(OriginResult, [H = {be_hurt, PosBeHurted} | T]) ->
    case lists:keyfind(be_hurt, 1,  OriginResult) of
        false ->
            merge_effect_result([H | OriginResult], T);
        {be_hurt, OldHurt} ->
            Result = lists:keyreplace(be_hurt, 1, OriginResult, {be_hurt, lists:usort(OldHurt ++ PosBeHurted)}),
            merge_effect_result(Result, T)
    end;
merge_effect_result(OriginResult, [H = {total_hurt, TotalHurt} | T]) ->
    case lists:keyfind(total_hurt, 1, OriginResult) of
        false ->
            merge_effect_result([H | OriginResult], T);
        {total_hurt, OldHurt} ->
            Result = lists:keyreplace(total_hurt, 1, OriginResult, {total_hurt, OldHurt + TotalHurt}),
            merge_effect_result(Result, T)
    end;
merge_effect_result(OriginResult, [H = {is_dead, DeadList} | T]) ->
    case lists:keyfind(is_dead, 1, OriginResult) of
        false ->
            merge_effect_result([H | OriginResult], T);
        {is_dead, OldDeadList} ->
            Result = lists:keyreplace(is_dead, 1, OriginResult, {is_dead, lists:usort(OldDeadList ++ DeadList)}),
            merge_effect_result(Result, T)
    end;
merge_effect_result(OriginResult, [H | T]) ->
    merge_effect_result([H | OriginResult], T).


trigger_passive_skill_after(APos, _TPos, EffectResult, IsTrigger, SkillId) ->
    %% 主动命中敌方后触发队友 after_ally_use_skill
    case combat_dict:get_round_var({hit_enemy_by_ally, APos}, []) of
        [] -> ok;
        _ ->
            case combat_dict:object(APos) of
                #fight_object{object_type = ?FIGHT_TYPE_SPRITE} -> skip;
                _ ->
                    [combat_util:trigger_passive_skill(OPos, APos, after_ally_use_skill)
                        || OPos <- combat_target:other_ally(APos),
                        case combat_dict:object(OPos) of
                            #fight_object{object_type = ?FIGHT_TYPE_SPRITE} -> false;
                            _ -> true
                        end]
            end
    end,
    %% 清理记录，避免影响下一技能
    combat_dict:set_round_var({hit_enemy_by_ally, APos}, []),
    combat_dict:set_round_var({enemy_hit_me, APos}, []),
    trigger_passive_skill_after2(APos, _TPos, EffectResult, IsTrigger, SkillId).

trigger_passive_skill_after2(_APos, _TPos, [], _, _SkillId) -> pass;

trigger_passive_skill_after2(APos, TPos, [{be_hurt, PosBeHurted} | T], IsTrigger, SkillId) ->
    [begin
        %% 反击BUFF
         case IsTrigger of
             is_triggered -> ok;
             _ ->
                 combat_buff:trigger_anti_attack(Pos, APos)
         end,
         %% 受到伤害时触发
         combat_util:trigger_passive_skill(Pos, APos, after_be_hurt_once),
         HurtTypes = hurt_type_skill(SkillId),
         case lists:member(spells, HurtTypes) of
             true ->
                 combat_util:trigger_passive_skill(Pos, APos, after_be_spells_hurt_once);
             _ -> ok
         end,
         case lists:member(physical, HurtTypes) of
             true ->
                 combat_util:trigger_passive_skill(Pos, APos, after_be_physical_hurt_once);
             _ -> ok
         end,
         case IsTrigger of
             is_triggered -> ok;
             _ ->
                 combat_util:trigger_passive_skill(Pos, APos, after_be_hurt_once2)
         end,
         [combat_util:trigger_passive_skill(AllyPos, APos, when_ally_be_hurt) || AllyPos <- combat_target:other_ally(Pos)]
     end || Pos <- PosBeHurted],
    trigger_passive_skill_after2(APos, TPos, T, IsTrigger, SkillId);

trigger_passive_skill_after2(APos, TPos, [{total_hurt, TotalHurt} | T], IsTrigger, SkillId) when TotalHurt > 0 ->
    OtherAlly = combat_target:other_ally(APos),
    [combat_util:trigger_passive_skill(OPos, TPos, after_ally_create_hurt_once) || OPos <- OtherAlly],
    trigger_passive_skill_after2(APos, TPos, T, IsTrigger, SkillId);

trigger_passive_skill_after2(APos, TPos, [{is_dead, DeadList} | T], IsTriggered, SkillId) ->
    ?COMBAT_INFO("dead list ~w",[DeadList]),
    combat_effect:trigger_passive_effect(APos, TPos, after_kill_enemy, SkillId, 0),
    [[trigger_passive_skill(P, D, when_dead_sys, SkillId) || #fight_object{pos = P} <- sys_objects(group(D))] || {D, _K} <- DeadList],
    special_cond_revive(DeadList),
    [combat_util:trigger_passive_skill(D, util:if_true(K>30, D, K), when_dead, SkillId) || {D, K} <- DeadList],
    combat_effect:trigger_passive_effect(APos, TPos, after_kill_enemy_back, SkillId, 0),
    combat_util:trigger_passive_skill(APos, TPos, after_kill_enemy, SkillId),
    case lists:keymember(APos, 2, DeadList) andalso IsTriggered =:= no_trigger of
        true ->
            OtherAlly = combat_target:other_ally(APos),
            %% 队友主动杀死敌方时触发
            [combat_util:trigger_passive_skill(OPos, after_ally_kill_enemy) || OPos <- OtherAlly];
        false ->
            pass
    end,
    case DeadList of 
        [{DeadPos, _} | _] ->
            OtherAlly2 = combat_target:other_ally(DeadPos),
            %% 队友被杀死时触发
            [combat_util:trigger_passive_skill(OPos, when_ally_dead) || OPos <- OtherAlly2],
            [combat_util:trigger_passive_skill(OPos, limit_pos_all_dead) || OPos <- OtherAlly2];
        _ -> pass
    end,

%%    %% 单位死亡时触发-回合单次
%%    case combat_dict:get_round_var({when_other_dead_once, APos}, 0) of
%%        0 ->
%%            combat_dict:acc_round_var({when_other_dead_once, APos}, 1),
%%            [[combat_util:trigger_passive_skill(OPos, when_other_dead_once) || OPos <- combat_target:other(DPos)] || {DPos, _} <- DeadList];
%%        _ -> skip
%%    end,
    %% 单位死亡时触发-回合单次
    %% @todo 2019.7.22 lfl修改,没看懂为什么要判断施法者触发一次后就不触发，修改为死亡时其余存活单位都触发一次
    [[begin
          case combat_dict:get_round_var({when_other_dead_once, OPos, DPos}, 0) of
              0 ->
                  combat_dict:acc_round_var({when_other_dead_once, OPos, DPos}, 1),
                  combat_util:trigger_passive_skill(OPos, when_other_dead_once);
              _ -> skip
          end
      end || OPos <- combat_target:other(DPos)] || {DPos, _} <- DeadList],

    %% 单位死亡时触发
    [[combat_util:trigger_passive_skill(OPos, when_other_dead) || OPos <- combat_target:other(DPos)] || {DPos, _} <- DeadList],

    case DeadList of
        [{TPos1, _} | _] ->
            combat_effect:add_buff_when_dead(TPos1, SkillId, 0);
        _ ->
            pass
    end,
    trigger_passive_skill_after2(APos, TPos, T, IsTriggered, SkillId);

trigger_passive_skill_after2(APos, TPos, [_H | T], IsTrigger, SkillId) ->
    trigger_passive_skill_after2(APos, TPos, T, IsTrigger, SkillId).

%% 特殊复活处理
special_cond_revive(DeadList) ->
    DeadList1 = [{Pos, group(Pos), combat_effect:attack(Pos)} || {Pos, _} <- DeadList, is_dead(Pos)],
    DeadList2 = util:keys_sort([3], DeadList1),
    do_special_cond_revive(DeadList2).
do_special_cond_revive([]) ->
    ok;
do_special_cond_revive([{Pos, Group, _Atk} | T]) ->
    case get_max_hp_to_revive(Group, Pos) of 
        true ->
            do_special_cond_revive(T);
        _ ->
            T1 = [{Pos1, Group1, Atk1} || {Pos1, Group1, Atk1} <- T, Group1 =/= Group],
            do_special_cond_revive(T1)
    end.
get_max_hp_to_revive(Group, Pos) ->
    AliveObjects = group_alive_objects(Group),
    L = [{Pos1, Hp} || #fight_object{pos = Pos1, hp = Hp} <- AliveObjects],
    L1 = util:keys_sort([2], L),
    do_get_max_hp_to_revive(L1, Pos).
do_get_max_hp_to_revive([], _Pos) ->
    false;
do_get_max_hp_to_revive([{DoPos, _} | T], Pos) ->
    trigger_passive_skill(DoPos, Pos, when_ally_be_dead),
    case is_dead(Pos) of 
        false -> true;
        _ -> do_get_max_hp_to_revive(T, Pos)
    end.

%% 技能伤害类型(物理/法术)
hurt_type_skill(SkillId) ->
    #skill_data{effect_list = EffectList} = skill_data:get_skill(SkillId),
    Check = fun(EffectBid) ->
        #effect_data{hurt_type = HurtType} = skill_data:get_effect(EffectBid),
        HurtType
            end,
    lists:usort([Check(EffectBid)|| EffectBid <- EffectList]).

%% 是否伤害技能
is_hurt_skill(SkillId) ->
    is_effect_type_skill(SkillId, hurt).

%% 治疗技能
is_cure_skill(SkillId) ->
    is_effect_type_skill(SkillId, add_hp).

%% 复活技能
is_revive_skill(SkillId) ->
    is_effect_type_skill(SkillId, revive).

%% 是否指定效果类型技能
is_effect_type_skill(SkillId, EffectType) ->
    #skill_data{effect_list = EffectList} = skill_data:get_skill(SkillId),
    has_effect_type(EffectList, EffectType).

has_effect_type(EffectList, EffectType) ->
    Check = fun(EffectBid) ->
        #effect_data{effect_type = EffectType1} = skill_data:get_effect(EffectBid),
        EffectType =:= EffectType1
            end,
    lists:any(Check, EffectList).


%% @doc 触发被动技能

trigger_passive_skill(Actor, Condition) ->
    trigger_passive_skill(Actor, 0, Condition, none, #{}).

trigger_passive_skill(Actor, Target, Condition) ->
    trigger_passive_skill(Actor, Target, Condition, none, #{}).

trigger_passive_skill(Actor, Target, Condition, ArgMaps) when is_map(ArgMaps) ->
    trigger_passive_skill(Actor, Target, Condition, none, ArgMaps);

trigger_passive_skill(Actor, Target, Condition, Param)->
    trigger_passive_skill(Actor, Target, Condition, Param, #{}).

trigger_passive_skill(Actor, Target, Condition, Param, ArgMaps) when is_integer(Actor) ->
    trigger_passive_skill(combat_dict:object(Actor), Target, Condition, Param, ArgMaps);

trigger_passive_skill(#fight_object{hp = Hp}, _Target, Condition, _Param, _ArgMaps) when Hp =< 0 andalso Condition =/= when_dead ->
    [];
trigger_passive_skill(FO = #fight_object{pos = Actor, passive_skills = PSkills0, round = Round}, Target, Condition, Param, ArgMaps) ->
    PSkills0_1 = case combat_buff:has_forgotten(FO) orelse combat_buff:has_forgotten1(FO) orelse combat_buff:has_forgotten2(FO) of
%%                  _ when Condition == after_all_ally_kill_enemy -> PSkills0;
                  true -> skill_lib:get_eqm_passive_skill(PSkills0);
                  false -> PSkills0
              end,
    PSkills0_2 = combat_dict:get_passive_skills(Actor),
    PSkills0_3 = [skill_data:get_skill(SId) || SId <- combat_buff:passive_skill_id(FO), is_integer(SId)],
    PSkills = select_passive_skill(PSkills0_1 ++ PSkills0_2 ++ PSkills0_3, ArgMaps),
    PSkillIds = passive_skills_by_condition(Actor, PSkills, Condition, Param),
    %% 被动技能也可能有CD
    PSkillIds1 = filter_when_cd_limit(Actor, Round, PSkillIds),
    PSkillIds2 = skill_lib:sort_skill_by_priority(PSkillIds1),
    %% ?COMBAT_INFO("====~w", [PSkills0_3]),
    ?COMBAT_INFO("trigger_passive_skill ~w==~w ~w ==~w ==> ~w == ~w", [Actor, Condition, Param, PSkillIds, PSkillIds1, ArgMaps]),
    Result = lists:flatten([use_passive_skill(Actor, Target, SBid) || SBid <- PSkillIds2]),
    case lists:keyfind(is_dead, 1, Result) of 
        {is_dead, DeadList} ->
            special_cond_revive(DeadList),
            [combat_util:trigger_passive_skill(D, util:if_true(K>30, D, K), when_dead, Param) || {D, K} <- DeadList],
            [[begin
                  case combat_dict:get_round_var({when_other_dead_once, OPos, DPos}, 0) of
                      0 ->
                          combat_dict:acc_round_var({when_other_dead_once, OPos, DPos}, 1),
                          combat_util:trigger_passive_skill(OPos, when_other_dead_once);
                      _ -> skip
                  end
              end || OPos <- combat_target:other(DPos)] || {DPos, _} <- DeadList];
        _ -> skip 
    end,
    case lists:keyfind(be_hurt, 1, Result) of 
        {be_hurt, BeHurtList} ->
         [combat_util:trigger_passive_skill(Pos2, Actor, after_be_hurt) || Pos2 <- BeHurtList];
        _ -> pass 
    end,
    case Result of
        [] -> pass;
        _ ->
            ?COMBAT_INFO("trigger passive skill ~w, ~w, result ~w",[Actor, PSkillIds1, Result])
    end,
    Result;
trigger_passive_skill(_, _Target, _Condition, _Param, _ArgMaps) ->
    [].

%% @doc 判断死亡的时候会不会触发使用技能

is_trigger_use_skill_when_dead(#fight_object{passive_skills = PSkills}) ->
    AllEffectIds = lists:flatten([EffectList || #skill_data{trigger_condition = when_dead, effect_list = EffectList} <- PSkills]),
    Effects = [skill_data:get_effect(Id) || Id <- AllEffectIds],
    lists:keymember(use_skill, #effect_data.effect_type, Effects).


use_passive_skill(ActorPos, TargetPos, SkillId) ->
    case not is_dead(ActorPos) andalso not is_dead(TargetPos) andalso is_revive_skill(SkillId) of
        true -> 
            ?COMBAT_INFO("revive actor==~w, skill_id=~w", [ActorPos, SkillId]),
            [];
        _ ->
            combat_dict:clean_skill_selected(ActorPos, SkillId),
            AO = #fight_object{round = Round} = combat_dict:object(ActorPos),
            #skill_data{cd = Cd, effect_list = EffectList, count = Count} = fetch_skill(AO, SkillId, passive_skill),
            save_skill_cd(ActorPos, SkillId, Round, max(0, Cd - 1) ),
            combat_dict:inc_round_use_skill_count(ActorPos, SkillId),
            combat_dict:inc_wave_use_skill_count(ActorPos, SkillId),
            ?COMBAT_INFO("use passive skill ~w,~w,~w, round ~w,skill cd ~w",[ActorPos, TargetPos, SkillId, Round, max(0, Cd-1)]),
            EffectList0 = [combat_effect:pre_process_effect(ActorPos, EId) || EId <- EffectList],

            EffectList1 = lists:flatten(lists:duplicate(Count, EffectList0)),
            %% 每个效果的目标单独算
            [combat_effect:process_skill_effect(ActorPos, TargetPos, Effect, by_passive, is_triggered, SkillId) || Effect <- EffectList1] 
    end.

a_fight_object_p() ->
    SpriteObjP =
    case combat_dict:object(?A_GROUP_SPRITE_POS) of
        SpO = #fight_object{} ->
            [to_fight_object_p(SpO, ?COMBAT_GROUP_A)];
        _ -> []
    end,
    case combat_dict:object(?A_GROUP_HALLOWS_POS) of 
        O1 = #fight_object{} ->
            SpriteObjP ++ [to_fight_object_p(O, ?COMBAT_GROUP_A) || O <- [O1 | a_objects()]];
        _ ->
            SpriteObjP ++ [to_fight_object_p(O, ?COMBAT_GROUP_A) || O <- a_objects()]
    end.

b_fight_object_p() ->
    SpriteObjP =
        case combat_dict:object(?B_GROUP_SPRITE_POS) of
            SpO = #fight_object{} ->
                [to_fight_object_p(SpO, ?COMBAT_GROUP_B)];
            _ -> []
        end,
    case combat_dict:object(?B_GROUP_HALLOWS_POS) of 
        O1 = #fight_object{} ->
            SpriteObjP ++ [to_fight_object_p(O, ?COMBAT_GROUP_B) || O <- [O1 | b_objects()]];
        _ ->
            SpriteObjP ++ [to_fight_object_p(O, ?COMBAT_GROUP_B) || O <- b_objects()]
    end.

object_buffs() ->
    lists:flatten([combat_buff:buff_plays(Pos, BuffList) || #fight_object{pos = Pos, buff_list = BuffList} <- a_objects() ++ b_objects()]).


%% @doc 使用技能的时候，每个效果会有个order（序列）

next_order() ->
    Order = combat_dict:effect_order(),
    combat_dict:save_effect_order(Order + 1),
    Order + 1.


init_when_use_skill(Actor, Target, SkillId, MapArgs) ->
    %% last hurt 是上个伤害效果造成的伤害，用于吸血等跟伤害有关的效果
    %% 每次在使用新的主动技能的时候，清掉上个技能的伤害效果的伤害
    combat_dict:pop_last_real_hurt(),
    combat_dict:pop_last_hurt_targets(),
    combat_dict:pop_acc_hurt_targets(),
    combat_dict:clean_skill_selected(Actor, SkillId),
    combat_dict:clean_last_hurt(),
    combat_dict:clean_last_crit_hurt(),
    combat_dict:clean_hp_per_after_hurt(),
    combat_dict:clean_targets_be_crit(),
    combat_dict:save_hurt_per(maps:get(per, MapArgs, ?BASE_DATA)),
    combat_dict:save_curt_per(maps:get(cure_per, MapArgs, ?BASE_DATA)),
    combat_dict:set_round_var({control_per, Actor}, maps:get(control_per, MapArgs, 0)),
    combat_dict:clean_cure_overflow(),
    combat_dict:clean_hurt_of_skill(),
    combat_dict:clean_trigger_when_hurt_more_than(),
    combat_dict:clean_reduce_buff_num(),
    combat_dict:clean_reduce_buff_list(),
    combat_dict:clean_distance_cleared(),
    combat_dict:clean_aid_info(),


    init_skill_play(Actor, Target, SkillId),
    %% 初始化技能的已经作用的目标
    combat_target:init_skill_targets_be_selected().

%% 一个技能（主动或者被动）有一个skill_play
%% 一个出手回合如果触发的被动技能可能会有多个skill_play
init_skill_play(Actor, Target, SkillId) ->
    {TalkPos, TalkContent} = gen_ai_talk(Actor, Target),
    SkillPlay = #skill_play{order = combat_dict:skill_order(), actor = Actor, target = Target, skill_bid = SkillId, effect_play = [],
        talk_pos = TalkPos, talk_content = TalkContent},
    combat_dict:push_skill_play(SkillPlay).

save_effect_play(EffectPlay = #effect_play{target = Target}) ->
    case combat_dict:pop_skill_play() of
        none ->
            SkillPlay = #skill_play{order = combat_dict:skill_order(), actor = EffectPlay#effect_play.actor, target = Target, skill_bid = 0, effect_play = [EffectPlay]},
            combat_dict:push_skill_play(SkillPlay);
        SkillPlay = #skill_play{effect_play = []} ->
            combat_dict:push_skill_play(SkillPlay#skill_play{target = Target, effect_play = [EffectPlay]});    %% 保证先后顺序
        SkillPlay = #skill_play{effect_play = OriPlays} ->
            combat_dict:push_skill_play(SkillPlay#skill_play{effect_play = OriPlays ++ [EffectPlay]})    %% 保证先后顺序
    end.

%% 取出这一回合所有的技能效果
pop_skill_plays() ->
    combat_dict:pop_all_skill_plays().

reset_play_(CR) -> CR#combat_role{is_play_over = false}.

reset_is_ready_(CR) -> CR#combat_role{is_ready = false}.

is_play_over(#combat_role{is_play_over = IsOver, is_offline = IsOffline}) -> IsOver orelse IsOffline.

is_ready(#combat_role{is_offline = true}) -> true;
is_ready(#combat_role{is_ready = IsReady}) -> IsReady.

is_auto(Rid, #combat{combat_roles = CombatRoles}) ->
    case lists:keyfind(Rid, #combat_role.id, CombatRoles) of
        false -> false;
        #combat_role{is_auto = IsAuto} -> IsAuto
    end.

is_offline(Rid, #combat{combat_roles = CombatRoles}) ->
    case lists:keyfind(Rid, #combat_role.id, CombatRoles) of
        false -> false;
        #combat_role{is_offline = IsOffline} -> IsOffline
    end.

is_offline(#combat_role{is_offline = IsOffline}) -> IsOffline.

fetch_skill(F, SkillId, Type = active_skill) ->
    case do_fetch_skill(F, SkillId, Type) of 
        S = #skill_data{is_normal_skill = ?true} ->
            case combat_buff:normal_skill_id(F) of 
                0 -> S;
                NewSkillId -> skill_data:get_skill(NewSkillId)
            end;
        false -> 
            skill_data:get_skill(SkillId);
        S -> S 
    end;
fetch_skill(F, SkillId, Type) ->
    do_fetch_skill(F, SkillId, Type).
do_fetch_skill(#fight_object{}, ?NORMAL_SKILL_ID, active_skill) ->
    %% 这个是由于没有配普攻，用默认的技能
    skill_data:get_skill(?NORMAL_SKILL_ID);
do_fetch_skill(_F, SkillId, _) when SkillId >= 900650 andalso SkillId =< 900700 ->
    skill_data:get_skill(SkillId);
do_fetch_skill(#fight_object{active_skills = ActiveSkills}, SkillId, active_skill) ->
    lists:keyfind(SkillId, #skill_data.bid, ActiveSkills);
do_fetch_skill(#fight_object{pos = Pos, passive_skills = PassiveSkills}, SkillId, passive_skill) ->
    case lists:keyfind(SkillId, #skill_data.bid, PassiveSkills) of 
        false -> 
            case lists:keyfind(SkillId, #skill_data.bid, combat_dict:get_passive_skills(Pos)) of 
                false -> skill_data:get_skill(SkillId);
                S -> S 
            end;
        S -> S 
    end.

random_one_active_skill(#fight_object{active_skills = Skills}) ->
    case util:rand_list([S || S = #skill_data{is_normal_skill = 0}<- Skills]) of
        undefined -> 0;
        #skill_data{bid = SkillId} ->SkillId
    end.

%% @doc 加天平模式下的属性
add_balance_attr(#combat{type = CombatType, combat_roles = CombatRoles}) ->
    case combat_type_data:is_use_balance_mode(CombatType) of
        0 -> false;
        Type ->
            ActionCount = combat_dict:action_count(),
            case combat_type_data:get_balance_attr({Type, ActionCount}) of
                [] -> false;
                Attr ->
                    ?COMBAT_INFO("add balance attr ~w",[Attr]),
                    Fun = fun(Pos) ->
                        FO = combat_dict:object(Pos),
                        NewBaseAttr = attr_calc:apply_attr_in_combat(FO#fight_object.base_attr, Attr),
                        combat_dict:save_object(FO#fight_object{base_attr = NewBaseAttr})
                    end,
                    lists:map(Fun, combat_dict:all()),
                    %% Msg = combat_type_data:get_balance_msg({Type, ActionCount}),
                    %% [combat:pack_send(CombatType, ConnPid, 12741, {Msg}) || #combat_role{conn_pid = ConnPid, watching = ?true} <- CombatRoles],
                    true
            end
    end.

group_alive_objects(?COMBAT_GROUP_A) ->
    alive_objects(a_objects());
group_alive_objects(?COMBAT_GROUP_B) ->
    alive_objects(b_objects()).

alive_objects(Objects) ->
    [O || O = #fight_object{hp = Hp} <- Objects, Hp > 0].

alive_objects() ->
    alive_objects(all_objects()).

all_objects() ->
    [combat_dict:object(P) || P <- combat_dict:all()].

a_objects() ->
    [combat_dict:object(P) || P <- combat_dict:all_a()].

b_objects() ->
    [combat_dict:object(P) || P <- combat_dict:all_b()].

sys_objects() ->
    sys_objects(?COMBAT_GROUP_A) ++ sys_objects(?COMBAT_GROUP_B).

sys_objects(?COMBAT_GROUP_A) ->
    case combat_dict:object(?A_GROUP_SYS_POS) of 
        none -> [];
        O -> [O] 
    end;
sys_objects(?COMBAT_GROUP_B) ->
    case combat_dict:object(?B_GROUP_SYS_POS) of 
        none -> [];
        O -> [O] 
    end.

init_a_pos(Combat, ObjectList) ->
    init_halo(?COMBAT_GROUP_A, ObjectList),
    init_hallows_attr(?COMBAT_GROUP_A, ObjectList),
    [init_a_pos_(Combat, O) || O <- ObjectList].

init_a_pos_(Combat, Object = #fight_object{object_type = ?FIGHT_TYPE_HALLOWS, object_bid = ObjectBid}) ->
    NewO = init_object(Combat, ?COMBAT_GROUP_A, Object), 
    combat_dict:save_object(NewO#fight_object{pos = ?A_GROUP_HALLOWS_POS}),
    combat_dict:set_group_bid_pos(?COMBAT_GROUP_A, ObjectBid, ?A_GROUP_HALLOWS_POS),
    ?A_GROUP_HALLOWS_POS;
init_a_pos_(Combat, Object = #fight_object{object_type = ?FIGHT_TYPE_SPRITE}) ->
    NewO = init_object(Combat, ?COMBAT_GROUP_A, Object),
    combat_dict:save_object(NewO#fight_object{pos = ?A_GROUP_SPRITE_POS}),
    ?A_GROUP_SPRITE_POS;
init_a_pos_(Combat, Object = #fight_object{object_type = ?FIGHT_TYPE_SYS}) ->
    NewO = init_object(Combat, ?COMBAT_GROUP_A, Object),
    combat_dict:save_object(NewO#fight_object{pos = ?A_GROUP_SYS_POS}),
    ?A_GROUP_SYS_POS;
init_a_pos_(Combat, Object = #fight_object{pos = Pos, object_bid = ObjectBid}) ->
    NewO = init_object(Combat, ?COMBAT_GROUP_A, Object), 
    combat_dict:save_object(NewO),
    combat_dict:set_group_bid_pos(?COMBAT_GROUP_A, ObjectBid, Pos),
    Pos.

init_b_pos(CombatType, ObjectList) ->
    init_halo(?COMBAT_GROUP_B, ObjectList),
    init_hallows_attr(?COMBAT_GROUP_B, ObjectList),
    [init_b_pos_(CombatType, O) || O <- ObjectList].

reset_b_pos(Combat, DefendList) ->
    combat_dict:clean_b_pos(),
    init_halo(?COMBAT_GROUP_B, DefendList),
    init_b_pos(Combat, DefendList).

init_b_pos_(Combat, Object = #fight_object{object_type = ?FIGHT_TYPE_HALLOWS, object_bid = ObjectBid}) ->
    NewO = init_object(Combat, ?COMBAT_GROUP_B, Object),
    combat_dict:save_object(NewO#fight_object{pos = ?B_GROUP_HALLOWS_POS}),
    combat_dict:set_group_bid_pos(?COMBAT_GROUP_B, ObjectBid, ?B_GROUP_HALLOWS_POS),
    ?B_GROUP_HALLOWS_POS;
init_b_pos_(Combat, Object = #fight_object{object_type = ?FIGHT_TYPE_SPRITE}) ->
    NewO = init_object(Combat, ?COMBAT_GROUP_B, Object),
    combat_dict:save_object(NewO#fight_object{pos = ?B_GROUP_SPRITE_POS}),
    ?B_GROUP_SPRITE_POS;
init_b_pos_(Combat, Object = #fight_object{object_type = ?FIGHT_TYPE_SYS}) ->
    NewO = init_object(Combat, ?COMBAT_GROUP_B, Object),
    combat_dict:save_object(NewO#fight_object{pos = ?B_GROUP_SYS_POS}),
    ?B_GROUP_SYS_POS;
init_b_pos_(Combat, Object = #fight_object{pos = Pos, object_bid = ObjectBid}) ->
    NewO = init_object(Combat, ?COMBAT_GROUP_B, Object),
    NewPos = Pos + ?MAX_PARTICIPANT_NUM,
    combat_dict:save_object(NewO#fight_object{pos = NewPos}),
    combat_dict:set_group_bid_pos(?COMBAT_GROUP_B, ObjectBid, NewPos),
    ?COMBAT_INFO("combat_start_b_attr pos=~w attr=~w", [Pos, NewO#fight_object.fight_attr]),
    NewPos.

init_hallows_attr(Group, ObjectList) ->
    case lists:keyfind(?FIGHT_TYPE_HALLOWS, #fight_object.object_type, ObjectList) of
        #fight_object{object_id = Id, awaken_type = SkillLev, lev = Step, hallows_looks = Looks, extra_data = Extra} ->
            Lucky = list_util:keyfind(?FIGHT_OBJECT_EXTRA_HALLOWS_LUCKY, Extra, 0),
            Seal = list_util:keyfind(?FIGHT_OBJECT_EXTRA_HALLOWS_SEAL, Extra, 0),
            combat_dict:set_hallows_attr(Group, {Id, Step, SkillLev, Looks, Lucky, Seal});
        _ -> ok
    end.

%% @doc 计算光环
init_halo(Group, FOList) ->
    CampList = [CampType || #fight_object{camp_type = CampType} <- FOList],
    CampHalo = calc_halo(combat_halo_data:list_camp_halo(), CampList, 0),
    ?COMBAT_INFO("init_halo===group=~w  camp_halo=~w", [Group, CampHalo]),
    combat_dict:set_group_halo(Group, CampHalo).
calc_halo([], _CampList, CampHalo) ->
    CampHalo1 = util:if_true(CampHalo < 100, CampHalo * 100, CampHalo),
    util:if_true(CampHalo1 < 10000, CampHalo1 * 100, CampHalo1);
calc_halo([Id | T], CampList, CampHalo) ->
    Data = #{pos_info := L} = combat_halo_data:get_camp_halo(Id),
    case check_halo_cond(maps:get(condition, Data, 0), CampList) of
        true ->
            case do_calc_halo(L, CampList) of
                true -> calc_halo(T, CampList, CampHalo * 100 + Id);
                _ -> calc_halo(T, CampList, CampHalo)
            end;
        _ -> calc_halo(T, CampList, CampHalo)
    end.

check_halo_cond(0, _) -> true;
check_halo_cond(Id, CampList) ->
    #{pos_info := L} = combat_halo_data:get_camp_halo(Id),
    do_calc_halo(L, CampList) =:= false.

do_calc_halo([], _CampList) ->
    true;
do_calc_halo([{CampType, Num} | T], CampList) ->
    case length([1 || Type <- CampList, Type =:= CampType]) =:= Num of
        true -> do_calc_halo(T, CampList);
        _ -> false 
    end.

%% 初始化战斗对象
init_object(#combat{type = CombatType}, Group, Object =#fight_object{object_type = OType}) ->
%%    RandSpeed = case combat_type_data:per_speed(CombatType) of
%%        0 -> util:rand(0,10) - util:rand(0, 10); %% 乱敏处理
%%        Per -> util:rand(0, round(Speed * Per / 100)) - util:rand(0, round(Speed * Per / 100))
%%    end,
    Object1 = process_passive_skill_for(CombatType, Object#fight_object{rand_speed = 0}),
    case OType >= ?FIGHT_TYPE_SPRITE of
        true ->
            Object1;
        _ ->
            Object2 = calc_formation_attr(Group, Object1),
            calc_hallows_attr(Group, Object2)
    end.

%% 处理被动技能的适用场合
process_passive_skill_for(CombatType, O = #fight_object{pos = 1, passive_skills = PassiveSkills}) ->
    Filter = fun(#skill_data{fit_combat_type = FitCombat}) ->
            lists:member(FitCombat, leader_skill_can_used(CombatType))
             end,
    NewPassiveSkills = lists:filter(Filter, PassiveSkills),
    O#fight_object{passive_skills = NewPassiveSkills};
process_passive_skill_for(_CombatType, O) -> O.

%% 计算阵法属性加成
calc_formation_attr(Group, Object) ->
    CampAttr = get_camp_halo_attr(combat_dict:get_group_halo(Group), []),
    combat_lib:add_base_attr(Object, CampAttr).
get_camp_halo_attr(0, AttrL) -> 
    AttrL;
get_camp_halo_attr(N, AttrL) ->
    CampAttr = 
    case N rem 100 of 
        0 -> [];
        CampId -> maps:get(attrs, combat_halo_data:get_camp_halo(CampId)) 
    end,
    NewAttrL = CampAttr ++ AttrL,
    get_camp_halo_attr(N div 100, NewAttrL).

calc_hallows_attr(Group, Object) ->
    HallowsAttr =
        case combat_dict:get_hallows_attr(Group) of
            {Id, Step, SkillLev, Looks, Lucky, Seal} ->
                hallows_lib:get_hallows_attr(Id, Step, SkillLev, Looks, Lucky, Seal, 2);
            _ ->
                []
        end,
    combat_lib:add_base_attr(Object, HallowsAttr).

%% chapter all trial area  这个是配置表配置的
leader_skill_can_used(?COMBAT_TYPE_CHAPTER) -> [chapter, all];
leader_skill_can_used(_) -> [all].

%% a  或   b
group(Pos) ->
    case combat_target:is_a(Pos) of
        true -> ?COMBAT_GROUP_A;
        _ -> ?COMBAT_GROUP_B
    end.

%% 敌方组
enemy_group(?COMBAT_GROUP_A) -> ?COMBAT_GROUP_B;
enemy_group(?COMBAT_GROUP_B) -> ?COMBAT_GROUP_A.

sort_order(Objects) ->
    Fun =
        fun(#fight_object{fight_attr = AAttr, pos = APos, power = APower, rand_speed = ARandSpeed},
            #fight_object{fight_attr = BAttr, pos = BPos, power = BPower, rand_speed = BRandSpeed}) ->
                {AAttr#attr.speed + ARandSpeed, APower, -APos} > {BAttr#attr.speed + BRandSpeed, BPower, -BPos}
        end,
    lists:sort(Fun, Objects).

%% @doc 检查技能目标合法性（优化版：all_use参数可无视控制）
-spec check_skill_target(APos::pos_integer(), TPos::pos_integer(), SkillId::pos_integer()) -> {true, NewTPos::pos_integer(), NewSkillId::pos_integer()} | false.
check_skill_target(APos, TPos, SkillId) ->
    AObject = combat_dict:object(APos),
    case skill_data:get_skill(SkillId) of
        #skill_data{trigger_param = all_use} ->
            %% 优化点：当技能标记为all_use时，直接跳过所有状态检查
            {true, TPos, SkillId};
        _ ->
            case check_action_state(AObject, TPos, TPos) of
                {true, NewTPos, NewSkillId} -> {true, NewTPos, NewSkillId};
                true -> {true, TPos, SkillId};
                _  ->
                    case is_ignore_buff(AObject, SkillId) of
                        true ->
                            {true, TPos, SkillId};
                        false ->
                            false
                    end;
                _ ->
                    false
            end
    end.

is_ignore_buff(#fight_object{} = AObject, SkillId) ->
    case skill_data:get_skill(SkillId) of
        #skill_data{trigger_param = TriggerParam} ->
            TPL = [ignore_forgotten1, ignore_forgotten2, ignore_forgotten3, ignore_forbidden_revive],
            case lists:member(TriggerParam, TPL) of
                true ->
                    ignore_special_buffs(AObject, TriggerParam);
                false ->
                    false
            end;
        _ ->
            false
    end.

ignore_special_buffs(#fight_object{} = AObject, ignore_forgotten) ->
    combat_buff:has_forgotten(AObject);
ignore_special_buffs(#fight_object{} = AObject, ignore_forgotten1) ->
    combat_buff:has_forgotten1(AObject);
ignore_special_buffs(#fight_object{} = AObject, ignore_forgotten2) ->
    combat_buff:has_forgotten2(AObject);
ignore_special_buffs(#fight_object{} = AObject, ignore_forgotten3) ->
    combat_buff:has_forgotten3(AObject);
ignore_special_buffs(AObject, ignore_forbidden_revive) ->
    combat_buff:has_forbidden_revive(AObject);
ignore_special_buffs(_AObject, _) ->
    false.

%% @doc 记录状态，判断是否需要重新选择技能
-spec check_select_new_skill(#fight_object{}) -> tuple().
check_select_new_skill(AObject) ->
    {combat_buff:has_dizzy(AObject), combat_buff:has_sleep(AObject), combat_buff:has_taunt(AObject), combat_buff:has_confusion(AObject), combat_buff:has_silence(AObject)}.

%% 眩晕、睡眠、嘲讽、混乱、沉默
-spec check_action_state(#fight_object{}, pos_integer(), pos_integer()) -> true | {true, TargetPos::pos_integer(), SkillId::pos_integer()} | {false, continue}.
check_action_state(AObject, TPos, FocusTarget) ->
    check_action_state(AObject, TPos, [dizzy, sleep, taunt, confusion, silence], FocusTarget).

check_action_state(_AObject, _TPos, [], _FocusTarget) -> true;
check_action_state(AObject, TPos, [dizzy | T], FocusTarget) ->
    case combat_buff:has_dizzy(AObject) of
        true ->
            ?COMBAT_INFO("has dizzy ~w ~n", [AObject#fight_object.pos]),
            {false, continue};
        false ->
            check_action_state(AObject, TPos,  T, FocusTarget)
    end;
check_action_state(AObject, TPos, [sleep| T], FocusTarget) ->
    case combat_buff:has_sleep(AObject) of
        true ->
            ?COMBAT_INFO("has sleep ~w ~n", [AObject#fight_object.pos]),
            {false, continue};
        false ->
            check_action_state(AObject, TPos, T, FocusTarget)
    end;
check_action_state(AObject = #fight_object{buff_list = Buffs}, TPos, [confusion| T], FocusTarget) ->
    case lists:keyfind(confusion, #combat_buff.buff_result_type, Buffs) of
        #combat_buff{buff_result = BuffResult} ->
            RealPos =
            case lists:keyfind(hurt_target, 1, BuffResult) of 
                {hurt_target, 1} ->
                    util:rand_list(combat_target:other_ally(pos(AObject)));
                _ -> 
                    combat_target:random_all_expect(pos(AObject))
            end,
            %% 混乱随机打某个人 包括敌方和友方
            ?COMBAT_INFO("has confusion ~w realtarget ~w ~n", [AObject#fight_object.pos, RealPos]),
            case RealPos of 
                undefined ->
                    {false, continue};
                _->
                    {true, RealPos, normal_skill_id(AObject)} 
            end;
        false ->
            check_action_state(AObject, TPos, T, FocusTarget)
    end;
check_action_state(AObject, TPos, [taunt| T], FocusTarget) ->
    case combat_buff:has_taunt(AObject) of
        {true, TauntTarget} ->
            ?COMBAT_INFO("has taunt ~w realtarget ~w ~n", [AObject#fight_object.pos, TauntTarget]),
            {true, TauntTarget, normal_skill_id(AObject)};
        false ->
            check_action_state(AObject, TPos, T, FocusTarget)
    end;
check_action_state(AObject, TPos, [silence| T], FocusTarget) ->
    case combat_buff:has_silence(AObject) of
        true ->
            ?COMBAT_INFO("has silence ~w ~n", [AObject#fight_object.pos]),
            {true, FocusTarget, normal_skill_id(AObject)};
        false ->
            check_action_state(AObject, TPos, T, FocusTarget)
    end.


select_passive_skill(PSkills, ArgMaps) ->
    case maps:get(active_or_passive, ArgMaps, undefined) of
        undefined -> PSkills;
        by_active -> PSkills;
        by_passive ->
            %% 装备被动可以被被动触发
            [S || S = #skill_data{type = eqm_passive_skill} <- PSkills]
    end.

passive_skills_by_condition(_Actor, PSkills, when_hp_less_than_by_ally_hurt, Param) ->
    [Bid || #skill_data{bid = Bid, trigger_condition = when_hp_less_than_by_ally_hurt, trigger_param = TriggerP} <- PSkills,
         Param < TriggerP];
passive_skills_by_condition(Actor, PSkills, limit_pos_all_dead, _Param) ->
    Fun = fun(#skill_data{bid = Bid, trigger_condition = Condition, trigger_param = TriggerP}, Acc) ->
        case Condition == limit_pos_all_dead of
            true ->
                DeadPosLists = list_util:keyfind(all_dead_pos, TriggerP, []),
                DoPosLists = list_util:keyfind(do_pos, TriggerP, []),
                case lists:member(Actor, DoPosLists) of
                    true ->
                        AllPos = combat_target:all_ally(Actor),
                        case [PosT || PosT <- AllPos, lists:member(PosT, DeadPosLists)] of
                            [] -> %% 未布阵指定位置 则不生效
                                Acc;
                            PosList -> %% 所有符合的位置 判断是否全部死亡
                                Objects = [combat_dict:object(P) || P <- PosList],
                                case [O || O = #fight_object{hp = Hp} <- Objects, Hp > 0] of
                                    [] ->
                                        [Bid | Acc];
                                    _ ->
                                        Acc
                                end
                        end;
                    _ ->
                        Acc
                end;
            _ ->
                Acc
        end
    end,
    lists:foldl(Fun, [], PSkills);
passive_skills_by_condition(Actor, PSkills, limit_pos_any_alive, _Param) ->
    Fun = fun(#skill_data{bid = Bid, trigger_condition = Condition, trigger_param = TriggerP}, Acc) ->
        case Condition == limit_pos_any_alive of
            true ->
                DeadPosLists = list_util:keyfind(any_alive_pos, TriggerP, []),
                DoPosLists = list_util:keyfind(do_pos, TriggerP, []),
                case lists:member(Actor, DoPosLists) of
                    true ->
                        AllPos = combat_target:all_ally(Actor),
                        Objects = [combat_dict:object(P) || P <- AllPos, lists:member(P, DeadPosLists)],
                        case [O || O = #fight_object{hp = Hp} <- Objects, Hp > 0] of
                            [] ->
                                Acc;
                            _ ->
                                [Bid | Acc]
                        end;
                    _ ->
                        Acc
                end;
            _ ->
                Acc
        end
          end,
    lists:foldl(Fun, [], PSkills);
passive_skills_by_condition(_Actor, PSkills, after_use_hurt_skill, SkillId) ->
    [Bid || #skill_data{bid = Bid, trigger_condition = after_use_hurt_skill, trigger_param = TriggerP} <- PSkills, targger_param(TriggerP, SkillId)];
passive_skills_by_condition(_Actor, PSkills, after_kill_enemy, SkillId) ->
    [Bid || #skill_data{bid = Bid, trigger_condition = after_kill_enemy, trigger_param = TriggerP} <- PSkills, targger_param(TriggerP, SkillId)];
passive_skills_by_condition(_Actor, PSkills, when_crit, SkillId) ->
    [Bid || #skill_data{bid = Bid, trigger_condition = when_crit, trigger_param = TriggerP} <- PSkills, targger_param(TriggerP, SkillId)];
passive_skills_by_condition(_Actor, PSkills, after_create_hurt, SkillId) ->
    [Bid || #skill_data{bid = Bid, trigger_condition = after_create_hurt, trigger_param = TriggerP} <- PSkills, targger_param(TriggerP, SkillId)];
passive_skills_by_condition(_Actor, PSkills, after_crit, SkillId) ->
    [Bid || #skill_data{bid = Bid, trigger_condition = after_crit, trigger_param = TriggerP} <- PSkills, targger_param(TriggerP, SkillId)];
passive_skills_by_condition(_Actor, PSkills, Condition, Param) ->
    [Bid || #skill_data{bid = Bid, trigger_condition = TriggerC, trigger_param = TriggherP} <- PSkills, TriggerC =:= Condition, targger_param(TriggherP, Param)].

targger_param(normal_skill, SkillId) when is_integer(SkillId) ->
    skill_lib:is_normal_skill(SkillId);
targger_param(physical, SkillId) when is_integer(SkillId) ->
    #skill_data{effect_list = EffList} = skill_data:get_skill(SkillId),
    Check = fun(EffectId) ->
            #effect_data{hurt_type = HurtType} = skill_data:get_effect(EffectId),
            HurtType =:= physical
            end,
    lists:any(Check, EffList);
targger_param(spells, SkillId) when is_integer(SkillId) ->
    #skill_data{effect_list = EffList} = skill_data:get_skill(SkillId),
    Check = fun(EffectId) ->
            #effect_data{hurt_type = HurtType} = skill_data:get_effect(EffectId),
            HurtType =:= spells
            end,
    lists:any(Check, EffList);
targger_param({not_skillgroups, SkillIds}, SkillId) ->
    not is_integer(SkillId) orelse not lists:member(skill_lib:skill_group(SkillId), SkillIds);
targger_param({limit_order, OrderLists}, _SkillId) ->
    lists:member(combat_dict:action_count(), OrderLists);
targger_param(_, _) -> true.

filter_when_cd_limit(Actor, Round, SkillIds) ->
    Filter = fun(SkillId) ->
        skill_cd_limit(Actor, SkillId, Round) =:= false andalso round_skill_cd_limit(Actor, SkillId) =:= false
    end,
    lists:filter(Filter, SkillIds).

%%%%%%%%%................ skill

%% return  true -> cannot use
skill_cd_limit(Pos, SkillId, CurrentR) ->
    case combat_dict:skill_cd(Pos, SkillId) of
        0 ->
            %% 没有使用过这个技能
            false;
        EndRound ->
            EndRound >= CurrentR
    end.

%% 技能回合限制
round_skill_cd_limit(Pos, SkillId) ->
    case skill_data:get_skill(SkillId) of 
        #skill_data{trigger_param = L} when is_list(L) ->
            case lists:keyfind(round_limit, 1, L) of
                {round_limit, Cd} ->
                    case combat_dict:round_use_skill_count(Pos, SkillId) >= Cd of
                        true ->
                            true;
                        _ ->
                            check_wave_skill_cd_limit(Pos, SkillId, L)
                    end;
                _ ->
                    check_wave_skill_cd_limit(Pos, SkillId, L)
            end;
        #skill_data{trigger_param = {wave_limit, Cd}} ->
            check_wave_skill_cd_limit(Pos, SkillId, Cd);
        #skill_data{trigger_param = {round_limit, Cd}} ->
            combat_dict:round_use_skill_count(Pos, SkillId) >= Cd;
        _ -> 
            false 
    end.
check_wave_skill_cd_limit(Pos, SkillId, L) when is_list(L) ->
    case lists:keyfind(wave_limit, 1, L) of
        {wave_limit, Cd} ->
            check_wave_skill_cd_limit(Pos, SkillId, Cd);
        _ -> false
    end;
check_wave_skill_cd_limit(Pos, SkillId, Cd) ->
    combat_dict:wave_use_skill_count(Pos, SkillId) >= Cd.


save_skill_cd(_Pos, _SkillId, _CurrentRound, 0) ->
    pass;
save_skill_cd(Pos, SkillId, CurrentRound, Cd) ->
    case combat_dict:is_no_cd() of
        true -> ok;
        false ->
            combat_dict:save_skill_cd(Pos, SkillId, CurrentRound + Cd)
    end.

%% 改变技能cd，all表示所有技能但不包括普通攻击，
change_skill_cd(#fight_object{round = Round, pos = Pos, active_skills = Skills}, all, Cd) ->
    Change = fun(#skill_data{is_normal_skill = ?false, bid = SkillId}) ->
                        EndRound = combat_dict:skill_cd(Pos, SkillId),
                        combat_dict:save_skill_cd(Pos, SkillId, max(0, max(Round, EndRound) + Cd));
                (_) -> ok
             end,
    [Change(S) || S <- Skills];
change_skill_cd(#fight_object{round = Round, pos = Pos, active_skills = Skills}, SkillGroupId, Cd) ->
    case lists:keyfind(SkillGroupId, #skill_data.group, Skills) of
        false ->
            ?COMBAT_INFO("change skill cd error ~w",[SkillGroupId]);
        #skill_data{bid = SkillId} ->
            EndRound = combat_dict:skill_cd(Pos, SkillId),
            ?COMBAT_INFO("change skill cd ~w,~w,~w,~w",[Pos, SkillId, Round, max(Round, EndRound) + Cd]),
            combat_dict:save_skill_cd(Pos, SkillId, max(0, max(Round, EndRound) + Cd))
    end.

skill_id_of_group(FO, 1) -> %% 找普攻技能
    normal_skill_id(FO);
skill_id_of_group(#fight_object{active_skills = Skills}, SkillGroupId) ->
    case lists:keyfind(SkillGroupId, #skill_data.group, Skills) of
        false ->
            error;
        #skill_data{bid = SkillId} ->
            SkillId
    end.


normal_skill_id(FO = #fight_object{object_type = ObjectType, object_bid = Bid, active_skills = ActiveSkills}) ->
    case combat_buff:normal_skill_id(FO) of 
        0 ->
            case lists:keyfind(1, #skill_data.is_normal_skill, ActiveSkills) of
                false ->
                    ?ERR("normal_skill_id error object type ~w, object bid ~w,~w", [ObjectType, Bid, ActiveSkills]),
                    ?NORMAL_SKILL_ID;
                #skill_data{bid = SkillId} ->
                    SkillId
            end;
        SkillId ->
            SkillId 
    end.

has_passive_skill(Pos, SkillGroups) when is_list(SkillGroups) ->
    lists:any(fun(SkillGroup) -> has_passive_skill(Pos, SkillGroup) end, SkillGroups);
has_passive_skill(Pos, SkillGroup) ->
    case combat_dict:object(Pos) of
        none -> false;
        #fight_object{passive_skills = PassiveSkills} ->
            lists:keymember(SkillGroup, #skill_data.group, PassiveSkills)
    end.


%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%%%%%%%%%%%%%%  转换成协议需要的数据 %%%%%%%%%%%%%%%%%

skill_cd_changed_notify(_Actor) ->
    ok.
    %% #fight_object{owner_id = {OwnerId, OwnerSrvId}, round = Round, active_skills = Skills, master_pid = Pid}
    %%     = combat_dict:object(Actor),
    %% case need_enter_combat(combat_dict:combat_type()) of
    %%     true when is_pid(Pid) ->
    %%         SkillPs = lists:filtermap(fun(SD) -> to_skill_p(Actor, SD) end, Skills),
    %%         Notify = {Actor, OwnerId, OwnerSrvId, Round, SkillPs},
    %%         Bin = proto_lib:pack(20007, Notify),
    %%         role:proxy_send(Pid, Bin);
    %%     _ -> pass
    %% end.

to_skill_p(Pos, #skill_data{bid = Bid}) ->
    case combat_dict:combat_type() of
        ?COMBAT_TYPE_ENDLESS ->
            EndRound1 = combat_dict:skill_cd(Pos, Bid),
            WaveCount = combat_dict:wave_action_count(),
            ActCount = combat_dict:action_count(),
            EndRound = max(0, EndRound1 - max(0, ActCount - WaveCount)),
            {true, #skill_p{skill_bid = Bid, end_round = EndRound}};
        _ ->
            EndRound = combat_dict:skill_cd(Pos, Bid),
            {true, #skill_p{skill_bid = Bid, end_round = EndRound}}
    end;
to_skill_p(_Pos, _) -> false.

calc_sprite_cd() ->
    ASpriteObjP = case combat_dict:object(?A_GROUP_SPRITE_POS) of
          ASpO = #fight_object{} ->
              calc_sprite_cd(ASpO);
          _ -> []
      end,
    case combat_dict:object(?B_GROUP_SPRITE_POS) of
        BSpO = #fight_object{} ->
            ASpriteObjP ++ calc_sprite_cd(BSpO);
        _ -> ASpriteObjP
    end.
calc_sprite_cd(#fight_object{pos = Pos, object_bid = Bid,active_skills = Skills, passive_skills = PassiveSkills, is_boss = IsBoss}) ->
    PassiveSkills0 = lists:filter(fun(SD) -> not skill_lib:is_eqm_passive_skill(SD) end, PassiveSkills),
    CliSkills = gen_skill_show(IsBoss, Bid, Skills ++ PassiveSkills0),
    SkillPs = lists:filtermap(fun(SD) -> to_skill_p(Pos, SD) end, CliSkills),
    [{Pos, SkillPs}].

to_fight_object_p(#fight_object{pos = Pos, owner_id = {OwnerId, OwnerSrvId}, object_type = Type
    ,object_id = Id, object_bid = Bid, object_name = Name, sex = Sex, career = Career, lev = Lev
    ,hp = Hp, hp_max = HpMax, face_id = FaceId, round = Round, active_skills = Skills, is_awake = IsAwake, star = Star, is_strong_partner = IsStrong,
    passive_skills = PassiveSkills, is_boss = IsBoss, extra_data = ExtraData, camp_type = CampType, sprites = Sprites}, Group) ->
    PassiveSkills0 = lists:filter(fun(SD) -> not skill_lib:is_eqm_passive_skill(SD) end, PassiveSkills),
    CliSkills = gen_skill_show(IsBoss, Bid, Skills ++ PassiveSkills0),
    SkillPs = lists:filtermap(fun(SD) -> to_skill_p(Pos, SD) end, CliSkills),
    #fight_object_p{
        pos = Pos
        ,group = Group
        ,owner_id = OwnerId
        ,owner_srv_id = OwnerSrvId
        ,object_type = Type
        ,object_id = Id
        ,object_bid = Bid
        ,object_name = Name
        ,sex = Sex
        ,career = Career
        ,lev = Lev
        ,hp = Hp
        ,hp_max = HpMax
        ,face_id = FaceId
        ,round = Round
        ,skills = SkillPs
        ,is_awake = IsAwake
        ,star = Star
        ,is_strong_partner = IsStrong
        ,extra_data = ExtraData
        ,camp_type = CampType
        ,sprites = Sprites
    }.

gen_skill_show(true, Bid, Skills) ->
    ?COMBAT_INFO("is boss ~w",[Bid]),
    case unit_data:get_skill_show(Bid) of
        [] ->
            gen_skill_show(false, Bid, Skills);
        CliSkills ->
            [skill_data:get_skill(Id) || Id <- CliSkills]
    end;
gen_skill_show(_, _, Skills0) ->
    Skills = [S || S = #skill_data{is_combat_hidden = IsHidden} <- Skills0, IsHidden =/= ?true],
    {CliSkills, _ } = list_util:split(4, Skills),
    CliSkills.

to_combat_order_p(Pos) ->
    Object = combat_dict:object(Pos),
    #combat_order_p{pos = Pos, distance = distance(Object), group = group(Pos)}.

%%%%%%%%%%%%%%%%%%%%%%
calc_attr(FO = #fight_object{}) ->
    Attr1 = combat_buff:gen_attr(FO),
    Attr2 = combat_effect:gen_attr(FO),
    Attr3 = passive_skill_gen_attr(FO),
    FightA = apply_attr_in_combat(FO#fight_object.base_attr, Attr1 ++ Attr2 ++ Attr3),
    FO1 = FO#fight_object{fight_attr = FightA},
    combat_dict:save_object(FO1),
    ?COMBAT_INFO("~w ~ts =combat_buff_attr=> ~w  ~w  ~w==>~w", [FO#fight_object.pos, FO#fight_object.object_name, FO#fight_object.buff_list, {Attr1, Attr2, Attr3}, FO#fight_object.base_attr, FightA]),
    FO1.
apply_attr_in_combat(BaseAttr, []) ->
    BaseAttr;
apply_attr_in_combat(BaseAttr, Additions) ->
    {ok, #attr_calc{attr = AttrAdd, ratio = Ratio}} = attr_data:do_sub_list(Additions, ?attr_calc_val, ?attr_calc_ratio, #attr_calc{}),
    Attr1 = attr_data:mix_attr_and_ratio(BaseAttr, Ratio),
    Attr2 = mix_attr_and_attr(BaseAttr, Attr1),
    mix_attr_and_attr(Attr2, AttrAdd).
mix_attr_and_attr(A1, A2) -> #attr{
    atk                      = max(0, util:round(A1#attr.atk                      + A2#attr.atk                      )),
    def_p                    = max(0, util:round(A1#attr.def_p                    + A2#attr.def_p                    )),
    def_s                    = max(0, util:round(A1#attr.def_s                    + A2#attr.def_s                    )),
    hp_max                   = max(0, util:round(A1#attr.hp_max                   + A2#attr.hp_max                   )),
    speed                    = max(0, util:round(A1#attr.speed                    + A2#attr.speed                    )),
    def                      = max(0, util:round(A1#attr.def                      + A2#attr.def                      )),
    hit_rate                 = max(0, util:round(A1#attr.hit_rate                 + A2#attr.hit_rate                 )),
    dodge_rate               = max(0, util:round(A1#attr.dodge_rate               + A2#attr.dodge_rate               )),
    crit_rate                = max(0, util:round(A1#attr.crit_rate                + A2#attr.crit_rate                )),
    crit_ratio               = max(0, util:round(A1#attr.crit_ratio               + A2#attr.crit_ratio               )),
    hit_magic                = util:round(A1#attr.hit_magic                + A2#attr.hit_magic                ),
    dodge_magic              = util:round(A1#attr.dodge_magic              + A2#attr.dodge_magic              ),
    tenacity                 = max(0, util:round(A1#attr.tenacity                 + A2#attr.tenacity                 )),
    dam                      = max(0, util:round(A1#attr.dam                      + A2#attr.dam                      )),
    res                      = util:round(A1#attr.res                      + A2#attr.res                      ),
    cure                     = util:round(A1#attr.cure                     + A2#attr.cure                     ),
    be_cure                  = util:round(A1#attr.be_cure                  + A2#attr.be_cure                  ),
    dam_p                    = max(0, util:round(A1#attr.dam_p                    + A2#attr.dam_p                    )),
    dam_s                    = max(0, util:round(A1#attr.dam_s                    + A2#attr.dam_s                    )),
    res_p                    = util:round(A1#attr.res_p                    + A2#attr.res_p                    ),
    res_s                    = util:round(A1#attr.res_s                    + A2#attr.res_s                    ),
    toughness                = util:round(A1#attr.toughness            + A2#attr.toughness                    )
}.

passive_skill_gen_attr(#fight_object{passive_skills = PassiveSkills, pos = Pos, object_bid = Bid, object_name = Name, camp_type = CampType}) ->
    case lists:keyfind(70102, #skill_data.group, PassiveSkills) of
        #skill_data{effect_list = [EffBid]} ->
            CampNum = lists:sum([1 || #fight_object{camp_type = CampType1, pos = Pos1} <- group_alive_objects(group(Pos)), Pos =/= Pos1, CampType =:= CampType1]),
            #effect_data{effect_param = EffectParam} = skill_data:get_effect(EffBid),
            ?COMBAT_INFO("passive_skill_gen_attr ~ts == ~w ==> EffectParam=~w", [Name, {Pos, Bid, CampType, CampNum}, EffectParam]),
            list_util:keyfind(CampNum, EffectParam, []);
        _ ->
            []
    end.


%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%%%%%%%%%%%  fight_object 属性 %%%%%%%%%%%%%%%%%%%%%%%
skill_order_ids(#fight_object{skill_order = SkillIds, buff_list = Buffs, active_skills = ActiveSkills}) ->
    case lists:keyfind(change_look, #combat_buff.buff_result_type, Buffs) of 
        #combat_buff{buff_result = BuffResult} ->
            case lists:keyfind(skill_order, 1, BuffResult) of 
                {skill_order, {GroupIds, SkillMapList}} ->
                    [begin 
                         #skill_data{bid = SkillId} = lists:keyfind(GroupId, #skill_data.group, ActiveSkills),
                         ?COMBAT_INFO("skill_order_ids ~w ==> ~w ==> ~w", [GroupId, SkillId, SkillMapList]),
                         list_util:keyfind(SkillId, SkillMapList, SkillId)
                     end || GroupId <- GroupIds];
                _ ->
                    SkillIds 
            end;
        _ ->
            SkillIds 
    end.

next_skill_order_ids(#fight_object{object_type = ?FIGHT_TYPE_SPRITE, skill_order = []}) ->
    [];
next_skill_order_ids(FO = #fight_object{skill_order = []}) ->
    ?ERR("没有配置出手技能:~w", [FO]),
    [];
%% @todo 精灵没有普通攻击
next_skill_order_ids(#fight_object{pos = Pos, skill_order = SkillIds}) when Pos == ?A_GROUP_SPRITE_POS orelse Pos == ?B_GROUP_SPRITE_POS ->
    SkillIds;
next_skill_order_ids(FO = #fight_object{pos = Pos, wave_round = Round}) when Pos > ?MAX_PARTICIPANT_NUM ->
    SkillIds = skill_order_ids(FO),
    [lists:nth((max(0, Round-1) rem length(SkillIds))+1, SkillIds), normal_skill_id(FO)];
next_skill_order_ids(FO = #fight_object{round = Round}) ->
    SkillIds = skill_order_ids(FO),
    [lists:nth((max(0, Round-1) rem length(SkillIds))+1, SkillIds), normal_skill_id(FO)].

object_type(#fight_object{object_type = Type}) -> Type.

pos(#fight_object{pos = Pos}) -> Pos.

%% 现在fight_object里面有owner_id 就是参战者的id  master_id 是 这个伙伴本来属于谁的
owner_id(#fight_object{master_id = {OwnerId, _}}) -> OwnerId.

owner_srv_id(#fight_object{master_id = {_, SrvId}}) -> SrvId.
%% 跑条距离
distance(#fight_object{distance = Distance}) -> Distance.

combat_round(Actor) when is_integer(Actor) ->
    combat_round(combat_dict:object(Actor));
combat_round(#fight_object{round = Round}) -> Round.

%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

is_a_all_dead() ->
    lists:all(fun is_dead/1, combat_dict:all_a()).

is_b_lose() ->
    is_boss_dead() orelse is_b_all_dead().

is_boss_dead() ->
    AllB = [combat_dict:object(Pos) || Pos <- combat_dict:all_b()],
    [FO || FO = #fight_object{is_boss = true} <- AllB, is_dead(FO)] =/= [].

is_b_all_dead() ->
    lists:all(fun is_dead/1, combat_dict:all_b()).

is_dead(Pos) when is_integer(Pos) ->
    O = combat_dict:object(Pos),
    is_dead(O);
is_dead(none) -> true;
is_dead(FO) ->
    combat_effect:hp(FO) =< 0.




gen_ai_talk(Actor, Target) ->
    case combat_dict:mon_talk(Actor) of
        {none, _} -> {0, <<>>};
        {actor, Content} ->
            LeaderName = combat_dict:a_leader_name(),
            Str = re:replace(Content, "#name#", LeaderName, [{return, binary}]),
            {Actor, Str};
        {target, Content} ->
            LeaderName = combat_dict:a_leader_name(),
            Str = re:replace(Content, "#name#", LeaderName, [{return, binary}]),
            {Target, Str}
    end.

%% @doc 是否达到了出手上限

is_reach_action_count_limit() ->
    ActionCount = combat_dict:action_count(),
    MaxActionCount = combat_type_data:get_max_action_count(combat_dict:combat_type()),
    ActionCount >= ?MAX_ROUND_OF_GROUP orelse
        combat_dict:action_count() >= ?MAX_ROUND_OF_GROUP orelse ActionCount > MaxActionCount.

is_reach_wave_action_count_limit() ->
    ActionCount = combat_dict:wave_action_count(),
    MaxActionCount = combat_type_data:get_max_action_count(combat_dict:combat_type()),
    ActionCount >= ?MAX_ROUND_OF_GROUP orelse ActionCount > MaxActionCount.

%% @doc 下一波怪的时候，删掉进攻方的行动条，一些buff, 加20%的血, 技能减一回合cd

process_object_when_next_wave(CombatType) ->
    HpParam = case combat_type_data:can_add_hp(CombatType) of
                  false -> 0;
                  true -> 0.2
              end,
    AllA = [combat_dict:object(A) || A <- combat_dict:all_a()],
    Clean = fun(FO = #fight_object{pos = Pos, hp = Hp, hp_max = HpMax}) ->
        FO1 = FO#fight_object{distance = 0,
            buff_list = combat_buff:clean_buff_when_next_wave(FO#fight_object.buff_list),
            hp = util:if_true(Hp > 0, min(HpMax, trunc(Hp + HpMax * HpParam)), Hp)
        },
        reduce_skill_cd(Pos),
        combat_dict:save_object(FO1)
    end,
    lists:map(Clean, AllA).

%% 所有技能减少一回合
reduce_skill_cd(Pos) ->
    [combat_dict:save_skill_cd(Pos, SkillId, max(0, EndRound - 1)) || {SkillId, EndRound} <- combat_dict:all_skill_cd(Pos)].

%% 保存技能的被动效果

save_passive_effect(ActorPos, PassiveEffectIds) ->
    FO = combat_dict:object(ActorPos),
    PassiveEffects = [skill_data:get_effect(Id) || Id <- PassiveEffectIds],
    combat_dict:save_object(FO#fight_object{passive_effects_of_skill = PassiveEffects}).

init_bless_ally_pos() ->
    AllObjects = [combat_dict:object(Pos) || Pos <- combat_dict:all()],
    BlessAllyPos = lists:filtermap(fun(#fight_object{pos = TempPos, passive_skills = PassiveSkills}) ->
                        case lists:any(fun(Skill) -> skill_lib:has_bless_effect(Skill) end, PassiveSkills) of
                            true -> {true, TempPos};
                            false -> false
                        end
    end, AllObjects),
    combat_dict:save_bless_ally_pos(BlessAllyPos).

can_quit_combat(#combat{type = ?COMBAT_TYPE_PK}) ->
    true;
can_quit_combat(#combat{type = ?COMBAT_TYPE_ENDLESS}) ->
    true;
can_quit_combat(#combat{type = ?COMBAT_TYPE_DIAL_PARTNER}) ->
    true;
can_quit_combat(#combat{type = ?COMBAT_TYPE_DIAL_DUN_HEAVEN}) ->
    true;
can_quit_combat(_Combat) ->
    {false, ?T("当前战斗不能直接退出")}.
