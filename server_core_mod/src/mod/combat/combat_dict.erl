%%%-------------------------------------------------------------------
%%% @author panhao
%%% @copyright (C) 2016, <COMPANY>
%%% @doc
%%%
%%% @end
%%% Created : 16. 十二月 2016 15:35
%%%-------------------------------------------------------------------
-module(combat_dict).
-author("Administrator").

-include("combat.hrl").


%% API
-export([
    object/1, save_object/1, save_object_element/3, order_list/0, save_order_list/1,
    all/0, all_a/0, all_b/0, save_all_a/1, save_all_b/1, skill_cd/2,
    save_skill_cd/3, pop_last_targets/0, get_last_targets/0, save_last_targets/1, effect_order/0,
    init_effect_order/0, save_effect_order/1, save_last_hurt/1, clean_last_hurt/0, last_hurt_value/0,
    next_pos/0, save_next_pos/1, push_buff_play/1, pop_all_buff_play/0,
    skill_targets_be_selected/0, save_skill_targets_be_selected/1,
    clean_skill_targets_be_selected/0, save_hp_per_after_hurt/1, clean_hp_per_after_hurt/0,
    pos_of_min_hp_per/0, save_combat_type/1, combat_type/0, save_targets_be_crit/1,
    targets_be_crit/0, clean_targets_be_crit/0, ai_trigger/1, save_ai_trigger/2,
    save_talk/2, mon_talk/1, save_a_leader_name/1, a_leader_name/0,clean_b_pos/0,
    all_skill_cd/1, clean_skill_cd/1, next_buff_id/0, save_reduce_buff_num/2, clean_reduce_buff_num/0,
    get_reduce_buff_num/1, clean_next_pos/0, save_replay/1, combat_replay/0, add_new_participant/1,
    save_actor_hp/1, get_actor_hp/0, save_add_buff_when_dead/1, pop_add_buff_when_dead/0,
    save_temporary_add_hit/1, get_temporary_add_hit/0, clean_temporary_add_hit/0,
    save_last_crit_hurt/1, clean_last_crit_hurt/0, last_crit_hurt_value/0,
    save_other_num_hurt_per/1, get_other_num_hurt_per/0, clean_other_num_hurt_per/0, del_other_num_hurt_per/0,
    save_all_alive_pos/1, pop_all_alive_pos/0
]).

-export([pop_last_hurt_targets/0, get_last_hurt_targets/0, save_last_hurt_targets/1]).
-export([pop_acc_hurt_targets/0, get_acc_hurt_targets/0, save_acc_hurt_targets/1]).
-export([pop_acc_once_hurt_target/0, get_acc_once_hurt_target/0, save_acc_once_hurt_target/1]).
-export([pop_last_real_hurt/0, get_last_real_hurt/0, acc_last_real_hurt/1]).

-export([set_group_bid_pos/3, get_group_bid_pos/2]).

-export([next_effect_order_start/0, next_effect_order_end/1]).

-export([set_wave_count/1, get_wave_count/0]).

-export([push_effect_play_cache/1, pop_effect_play_cache/0]).

-export([push_buff_play_cache/1, pop_buff_play_cache/0]).

-export([push_skill_play/1, pop_skill_play/0, pop_all_skill_plays/0, skill_plays/0]).

-export([action_count/0, inc_action_count/0, save_wave_begin_time/0, wave_begin_time/0]).

-export([get_curt/1, get_hurt/1, save_hurt/2, save_curt/2, save_a_group_hurt/1, a_group_hurt/0]).

-export([save_last_cure/1, get_last_cure/0]).

-export([get_be_hurt/1, save_be_hurt/2]).

-export([save_a_group_boss_hurt/1, a_group_boss_hurt/0]).

-export([notice_end_soon_count/0, incr_notice_end_soon_count/0]).

-export([save_use_skill_when_trigger/4, save_use_skill_when_trigger/5, use_skill_when_trigger/0, save_dead_monster/1, get_dead_monsters/0,
    is_use_skill_when_trigger/1]).

-export([save_continue_attack_skill/1, continue_attack_skill/0, save_hurt_per/1, hurt_per/0, save_cure_overflow/2,
    get_cure_overflow/1, clean_cure_overflow/0, save_curt_per/1, curt_per/0]).

-export([save_hurt_of_skill/2, hurt_of_skill/1, clean_hurt_of_skill/0, save_trigger_when_hurt_more_than/1,
    is_trigger_when_hurt_more_than/1, clean_trigger_when_hurt_more_than/0]).

-export([save_last_round_begin_notify/1, last_round_begin_notify/0]).

-export([save_distance_cleared/1, distance_cleared/0, clean_distance_cleared/0]).

-export([save_aid_info/4, clean_aid_info/0, take_aid_info/1, is_no_cd/0, set_no_cd/1]).

-export([incr_revive_count/0, revive_count/0, save_temporary_effect_play/1, temporary_effect_play/0]).

-export([save_be_hurt_of_effect/2, be_hurt_of_effect/1, clean_be_hurt_of_effect/1]).

-export([save_bless_ally_pos/1, bless_ally_pos/0, wave_action_count/0, clean_wave_action_count/0, incr_wave_action_count/0]).

-export([use_skill_count/1, incr_use_skill_count/1, clean_use_skill_count/0]).

-export([save_disconnect_timer/1, clean_disconnect_timer/0]).

-export([push_rand_begin_deads/1, get_rand_begin_deads/0]).

-export([save_combat_arg/1, combat_arg/0]).

-export([add_skill_target/1, get_skill_target/0, clean_skill_target/0]).

-export([get_hp_to_all_average/1, save_hp_to_all_average/2, clean_hp_to_all_average/0]).

-export([init_skill_order/0, skill_order/0, inc_skill_order/0]).

-export([round_use_skill_count/2, inc_round_use_skill_count/2]).

-export([wave_use_skill_count/2, inc_wave_use_skill_count/2]).

-export([save_avg_lev/2, get_avg_lev/1]).

-export([set_damage_deepened/2, get_damage_deepened/1]).

-export([set_damage_reduction/2, get_damage_reduction/1]).

-export([set_effect_hit/2, get_effect_hit/1]).

-export([push_rand_begin_all_dps/1, get_rand_begin_all_dps/0, erase_rand_begin_all_dps/0]).

-export([set_effect_dodge/2, get_effect_dodge/1]).

-export([init_round_var/0, get_round_var/2, set_round_var/2, acc_round_var/2]).

-export([get_var/2, set_var/2, acc_var/2]).

-export([set_suppress/1, get_suppress/0]).

-export([set_formation/2, get_formation/1]).

-export([save_ago_effect_target/1, get_ago_effect_target/0]).

-export([set_passive_skills/2, get_passive_skills/1]).

-export([set_group_halo/2, get_group_halo/1]).

-export([init_hallows_round/1, inc_hallows_round/0, get_hallows_round/1]).

-export([save_over_hp_to_shield/2, get_over_hp_to_shield/1, clean_over_hp_to_shield/0]).

-export([set_power/2, get_power/1]).

-export([set_hallows_attr/2, get_hallows_attr/1]).
-export([get_star_info/0, save_star_info/1]).

-export([save_hallow_refine_dps/2, get_hallow_refine_dps/1, clean_hallow_refine_dps/0]).

-export([save_impute_buff_list/2, clean_impute_buff_list/0, impute_buff_list/0]).

-export([get_a_max_num_def/0, put_a_max_num_def/1]).
-export([get_b_max_num_def/0, put_b_max_num_def/1]).
-export([get_a_halo_dizzy_num/0, save_a_halo_dizzy_num/1]).
-export([get_b_halo_dizzy_num/0, save_b_halo_dizzy_num/1]).
-export([get_a_control_info/0, save_a_control_info/2]).
-export([get_a_kill_info/0, put_a_kill_info/1]).
-export([get_b_kill_info/0, put_b_kill_info/1]).
-export([get_a_continue_hurt/0, put_a_continue_hurt/2]).
-export([get_b_continue_hurt/0, put_b_continue_hurt/2]).
-export([get_a_revive_count/0, put_a_revive_count/1]).
-export([get_b_revive_count/0, put_b_revive_count/1]).
-export([get_a_dodge_count/0, acc_a_dodge_count/0]).
-export([get_b_dodge_count/0, acc_b_dodge_count/0]).
-export([get_anti_kill_count/0, acc_anti_kill_count/0]).
-export([get_b_anti_kill_count/0, acc_b_anti_kill_count/0]).
-export([get_halo_kill_count/0, acc_halo_kill_count/0]).
-export([get_b_halo_kill_count/0, acc_b_halo_kill_count/0]).
-export([get_a_sprite_kill_count/0, acc_a_sprite_kill_count/0]).
-export([get_a_fire_buff_num/0, put_a_fire_buff_num/1]).
-export([get_b_fire_buff_num/0, put_b_fire_buff_num/1]).
-export([pop_del_all_group_buff/0, save_del_all_group_buff/1]).
-export([pop_who_use_skill/0, get_who_use_skill/0, save_who_use_skill/1]).
-export([save_death_mark_deads/1, pop_death_mark_deads/0]).
-export([clean_skill_selected/2, set_skill_selected/3, get_skill_selected/2]).
-export([set_now_skill_select/1, get_now_skill_select/0]).
-export([set_temp_be_hurt/2, get_temp_be_hurt/1]).
-export([get_sprite_cd_info/0, save_sprite_cd_info/1]).

-export([init_buff_be_hurt/0, set_buff_be_hurt/1, get_buff_be_hurt/0]).
-export([pop_get_speed_pos_list/0, push_get_speed_pos_list/1]).
-export([clean_reduce_buff_list/0, get_reduce_buff_list/1, save_reduce_buff_list/2]).

save_combat_type(CombatType) ->
    put(combat_type, CombatType).

combat_type() ->
    get(combat_type).

save_combat_arg({_M, _F, A}) ->
    put(combat_arg, A);
save_combat_arg(A) ->
    put(combat_arg, A).

combat_arg() ->
    get(combat_arg).

order_list() ->
    get(order_list).

save_order_list(List) when is_list(List)->
    put(order_list, List).

-spec object(integer()) -> #fight_object{}.
object(Pos) ->
    get({object, Pos}, none).

save_object(Object = #fight_object{pos = Pos}) ->
    put({object, Pos}, Object).

save_object_element(Pos, Idx, Val) ->
    O = object(Pos),
    save_object(setelement(Idx, O, Val)).

%% @doc 所有进攻方的单位位置
-spec all_a() -> [integer()].
all_a() ->
    get(all_participant_a).

%% @doc All [integer]
save_all_a(All) when is_list(All) ->
    put(all_participant_a, [Pos || Pos <- All, Pos =/= ?A_GROUP_HALLOWS_POS andalso Pos =/= ?A_GROUP_SPRITE_POS]).

all_b() ->
    get(all_participant_b).

save_all_b(All) when is_list(All) ->
    put(all_participant_b, [Pos || Pos <- All, Pos =/= ?B_GROUP_HALLOWS_POS andalso  Pos =/= ?B_GROUP_SPRITE_POS]).

set_group_bid_pos(Group, Bid, Pos) ->
    put({group_bid_pos, Group, Bid}, Pos).

get_group_bid_pos(Group, Bid) ->
    get({group_bid_pos, Group, Bid}, none).

%% 加新的战斗单位
add_new_participant(Pos) ->
    case combat_target:is_a(Pos) of
        true ->
            NewA = [Pos | lists:delete(Pos, all_a())],
            save_all_a(NewA);
        false ->
            NewB = [Pos | lists:delete(Pos, all_b())],
            save_all_b(NewB)
    end.

clean_b_pos() ->
    AllB = erase(all_participant_b),
    [begin erase({last_skill_used, Pos}), erase({skill_cd, Pos}, erase({hurt_statistics, Pos},
        erase({curt_statistics, Pos}))) end || Pos <- AllB].


all() -> all_a() ++ all_b().

%% @doc 返回本场战斗技能的使用次数
wave_use_skill_count(Pos, SkillId) ->
    case get({wave_skill, Pos}) of
        L = [_|_] -> list_util:keyfind(SkillId, L, 0);
        _ -> 0
    end.

inc_wave_use_skill_count(Pos, SkillId) ->
    case get({wave_skill, Pos}) of
        L = [_|_] -> put({wave_skill, Pos}, lists:keystore(SkillId, 1, L, {SkillId, list_util:keyfind(SkillId, L, 0) + 1}));
        _ -> put({wave_skill, Pos}, [{SkillId, 1}])
    end.

%% @doc 返回技能的end_round
-spec skill_cd(integer(), integer()) -> integer().
skill_cd(Pos, SkillId) ->
    AllCds = get({skill_cd, Pos}, []),
    list_util:keyfind(SkillId, AllCds, 0).

save_skill_cd(Pos, SkillId, EndRound) ->
    AllCds = get({skill_cd, Pos}, []),
    NewCds = lists:keystore(SkillId, 1, AllCds, {SkillId, EndRound}),
    put({skill_cd, Pos}, NewCds).

all_skill_cd(Pos) ->
    get({skill_cd, Pos},[]).

clean_skill_cd(Pos) ->
    erase({skill_cd, Pos}).

%% 回合技能使用情况
round_use_skill_count(Pos, SkillId) ->
    NowRound = action_count(),
    case get({round_skill, Pos}) of 
        {NowRound, L} -> list_util:keyfind(SkillId, L, 0);
        _ -> 0
    end.

inc_round_use_skill_count(Pos, SkillId) ->
    NowRound = action_count(),
    case get({round_skill, Pos}) of 
        {NowRound, L} -> put({round_skill, Pos}, {NowRound, lists:keystore(SkillId, 1, L, {SkillId, list_util:keyfind(SkillId, L, 0) + 1})});
        _ -> put({round_skill, Pos}, {NowRound, [{SkillId, 1}]})
    end.

pop_acc_hurt_targets() ->
    erase(acc_hurt_targets, []).

get_acc_hurt_targets() ->
    get(acc_hurt_targets, []).

save_acc_hurt_targets(LastTargets) ->
    put(acc_hurt_targets, lists:umerge(LastTargets, get_acc_hurt_targets())).

pop_acc_once_hurt_target() ->
    erase(acc_once_hurt_target, []).

get_acc_once_hurt_target() ->
    get(acc_once_hurt_target, []).

save_acc_once_hurt_target(LastTargets) ->
    put(acc_once_hurt_target, lists:umerge(LastTargets, get_acc_once_hurt_target())).

pop_last_hurt_targets() ->
    erase(last_hurt_targets, []).

get_last_hurt_targets() ->
    get(last_hurt_targets, []).

%% @doc 保存上个效果的目标
save_last_hurt_targets(LastTargets) ->
    put(last_hurt_targets, LastTargets).

pop_last_targets() ->
    erase(last_targets, []).

get_last_targets() ->
    get(last_targets, []).

%% @doc 保存上个效果的目标
save_last_targets(LastTargets) ->
    put(last_targets, LastTargets).

%% 缓存效果播报处理
pop_effect_play_cache() ->
    erase(effect_play_cache, []).

push_effect_play_cache(EffectPlay) ->
    put(effect_play_cache, [EffectPlay | get(effect_play_cache, [])]).

%% 缓存BUFF播报处理
pop_buff_play_cache() ->
    erase(buff_play_cache, []).

push_buff_play_cache(BuffPlays) ->
    put(buff_play_cache, BuffPlays ++ get(buff_play_cache, [])).


%% @doc 保存技能播报
%% SkillPlay #skill_play{}
push_skill_play(SkillPlay) ->
    OriPlays = get(skill_play, []),
    put(skill_play, [SkillPlay | OriPlays]).

%% @doc 取出最新的一个技能播报
pop_skill_play() ->
    case get(skill_play) of
        [SkillPlay | Other] when is_record(SkillPlay, skill_play) ->
            put(skill_play, Other),
            SkillPlay;
        _ -> none
    end.

%% @doc 取出所有的技能播报
pop_all_skill_plays() ->
    case erase(skill_play) of
        undefined -> [];
        Plays -> lists:reverse(Plays)
    end.

skill_plays() ->
    get(skill_play, []).

%% @doc 独立的buff_play
push_buff_play(BuffPlay) when is_record(BuffPlay, buff_play) ->
    ?COMBAT_INFO("===add_buff_play==~w", [BuffPlay]),
    OriPlays = get(buff_play, []),
    put(buff_play, [BuffPlay | OriPlays]).

pop_all_buff_play() ->
    case erase(buff_play) of
        undefined -> [];
        Plays -> lists:reverse(Plays)
    end.

%% @doc 保存回合开始时死亡的单位
push_rand_begin_deads({D, K}) ->
    OriPlays = get(rand_begin_deads, []),
    put(rand_begin_deads, [{D, K} | OriPlays]).

get_rand_begin_deads() ->
    case erase(rand_begin_deads) of
        undefined -> [];
        L -> L
    end.

%% @doc 保存受到的持续伤害伤害值
push_rand_begin_all_dps({Pos, Dps}) ->
    DpsList = get(push_rand_begin_all_dps, []),
    AllDps = list_util:keyfind(Pos, DpsList, 0) + Dps,
    NewDpsList = lists:keystore(Pos, 1, DpsList, {Pos, AllDps}),
    put(push_rand_begin_all_dps, NewDpsList).

get_rand_begin_all_dps() ->
    case get(push_rand_begin_all_dps) of
        undefined -> [];
        L -> L
    end.

erase_rand_begin_all_dps() ->
    erase(push_rand_begin_all_dps).

%% 技能播报顺序
save_all_alive_pos(PosLists) ->
    put(all_alive_pos, PosLists).

pop_all_alive_pos() ->
    erase(all_alive_pos).

%% 技能播报顺序
init_skill_order() ->
    put(skill_order, 1).

skill_order() ->
    get(skill_order, 1).

inc_skill_order() ->
    put(skill_order, skill_order() + 1).

%% @doc 效果的序列
init_effect_order() ->
    put(effect_order, 0).

effect_order() ->
    get(effect_order, 0).

save_effect_order(Order) ->
    put(effect_order, Order).

next_effect_order_start() ->
    Order = combat_dict:effect_order(),
    case put(next_effect_order, true) of 
        undefined ->
            combat_dict:save_effect_order(Order + 1),
            {true, Order + 1};
        _ -> {false, Order}
    end.

next_effect_order_end(true) ->
    erase(next_effect_order);
next_effect_order_end(_) ->
    pass.

%% @doc 一个技能上个效果打的伤害
save_last_hurt(Hurt) ->
    put(effect_hurt, Hurt).

clean_last_hurt() ->
    put(effect_hurt, 0).

last_hurt_value() ->
    get(effect_hurt, 0).

pop_last_real_hurt() ->
    erase(last_real_hurt, 0).

get_last_real_hurt() ->
    get(last_real_hurt, []).

acc_last_real_hurt({Pos, Val}) ->
%%    put(last_real_hurt, get_last_real_hurt() + Val).
    put(last_real_hurt, lists:keystore(Pos, 1, get_last_real_hurt(), {Pos, Val})).

%% @doc 一个技能上个效果打的暴击伤害
save_last_crit_hurt(Hurt) ->
    put(effect_crit_hurt, Hurt).

clean_last_crit_hurt() ->
    put(effect_crit_hurt, 0).

last_crit_hurt_value() ->
    get(effect_crit_hurt, 0).

%% @doc 保存需要死亡加buff数据 如:神灵大祭司的灵魂印记
save_add_buff_when_dead(AddList) ->
    case get(add_buff_when_dead) of
        undefined ->
            put(add_buff_when_dead, AddList);
        Old ->
            put(add_buff_when_dead, lists:usort(AddList ++ Old))
    end.
pop_add_buff_when_dead() ->
    erase(add_buff_when_dead).

%% @doc 保存下次该谁出手的位置, 比如一个技能是拉条，直接把某个人拉到下个出手的位置
save_next_pos(Pos) ->
    put(next_pos, Pos).

next_pos() ->
    erase(next_pos).

%% @doc 下一波怪清掉最先出手的位置
clean_next_pos() ->
    erase(next_pos).


%% @doc 一个技能已经打过的目标
skill_targets_be_selected() ->
    get(skill_targets_be_selected).

save_skill_targets_be_selected(Targets) when is_list(Targets) ->
    put(skill_targets_be_selected, Targets).

clean_skill_targets_be_selected() ->
    erase(skill_targets_be_selected).

%% @doc 所有单位出手的次数, 目前只在第一次出手的时候保存了这个值
action_count() ->
    get(action_count, 0).

inc_action_count() ->
    put(action_count, action_count() + 1).

wave_action_count() ->
    get(wave_action_count, 0).

clean_wave_action_count() ->
    erase(wave_action_count).

incr_wave_action_count() ->
    C = wave_action_count(),
    put(wave_action_count, C + 1).

%% 设置当前波数
set_wave_count(Wave) ->
    put(wave_count, Wave).

get_wave_count() ->
    get(wave_count, 1).

%% @doc 一个技能造成伤害的时候，目标最终血量千分比
save_hp_per_after_hurt({Pos, Per}) ->
    Old = get(hp_per_after_hurt, []),
    put(hp_per_after_hurt, [{Pos, Per} | Old]).

clean_hp_per_after_hurt() ->
    erase(hp_per_after_hurt).

%% @doc 血量比例最少的那个位置
pos_of_min_hp_per() ->
    case get(hp_per_after_hurt, []) of
        [] -> none;
        All ->
            [{Pos, HpPer} | _] = lists:keysort(2, All),
            {Pos, HpPer}
    end.

%% @doc 保存被暴击的目标
save_targets_be_crit(Targets) ->
    put(targets_be_crit, Targets).

targets_be_crit() ->
    get(targets_be_crit, []).

clean_targets_be_crit() ->
    erase(targets_be_crit).

%% @doc 已经触发的ai
ai_trigger(Pos) ->
    get({mon_ai_trigger, Pos}, []).

%% @doc 保存这个单位已经触发的AI，因为有的AI是一场战斗只能触发一次
save_ai_trigger(Pos, AiId) ->
    Old = get({mon_ai_trigger, Pos}, []),
    put({mon_ai_trigger, Pos}, [AiId | Old]).

%% @doc 保存怪物说话
save_talk(Pos, Talk) ->
    put({mon_ai_talk, Pos}, Talk).

mon_talk(Pos) ->
    erase({mon_ai_talk, Pos}, {none, <<>>}).

%% @doc 保存进攻方队长的名字
save_a_leader_name(Name) ->
    put(a_leader_name, Name).

a_leader_name() ->
    get(a_leader_name, <<>>).

%% @doc 如果某个效果是使用个技能，则先保存起来，在上个技能都执行完之后才用这个技能

save_use_skill_when_trigger(APos, TPos, SkillId, BySkillId) ->
    save_use_skill_when_trigger(APos, TPos, SkillId, BySkillId, #{}).
save_use_skill_when_trigger(APos, TPos, SkillId, BySkillId, Arg) ->
    incr_use_skill_count({APos, BySkillId}),
    Old = get(use_skill_when_trigger, []),
    case lists:keyfind(APos, 1, Old) of
        false ->
            put(use_skill_when_trigger, Old ++ [{APos, TPos, SkillId, Arg}]);
        _ -> pass
    end.

is_use_skill_when_trigger(APos) ->
    Old = get(use_skill_when_trigger, []),
    case lists:keyfind(APos, 1, Old) of
        false ->
            false;
        _ -> true
    end.

use_skill_when_trigger() ->
    erase(use_skill_when_trigger, []).

%% 保存连击时要用到的技能id
save_continue_attack_skill(SkillId) ->
    put(continue_attack_skill, SkillId).

continue_attack_skill() ->
    erase(continue_attack_skill, 0).

%% 保存这次伤害的用到的比例,目前是连击用
save_hurt_per(HurtPer) when is_integer(HurtPer) ->
    put(hurt_per, HurtPer).

hurt_per() ->
    get(hurt_per, ?BASE_DATA).

%% 存放前效果目标
save_ago_effect_target(Targets) ->
    put(ago_effect_target, Targets).

get_ago_effect_target() ->
    get(ago_effect_target, []).

%% 保存这次治疗的用到的比例,目前是连击用
save_curt_per(HurtPer) when is_integer(HurtPer) ->
    put(curt_per, HurtPer).

curt_per() ->
    get(curt_per, ?BASE_DATA).

%% 处理斯芬克斯额外目标伤害系数的技能效果,1、效果选择时保存增加了几个目标&目标伤害系数，伤害计算时使用，效果结束后清除
save_other_num_hurt_per(HurtPer) ->
    put(other_num_hurt_per, HurtPer).

get_other_num_hurt_per() ->
    get(other_num_hurt_per, undefined).

del_other_num_hurt_per() ->
    case get_other_num_hurt_per() of
        {DpsNum, Num, HurtPer} when DpsNum == 0 ->
            save_other_num_hurt_per({DpsNum + 1, Num, HurtPer});
        {DpsNum, Num, HurtPer} ->
            save_other_num_hurt_per({DpsNum, max(0, Num - 1), HurtPer});
        _ -> ok
    end.

clean_other_num_hurt_per() ->
    erase(other_num_hurt_per).

%% 记录回复血量
save_actor_hp(AddHp) ->
    put(actor_add_hp, get_actor_hp() + AddHp).

%% 获取回复血量
get_actor_hp() ->
    erase(actor_add_hp, 0).

%% ----记录伤害溢出
save_over_hp_to_shield(APos, Val) ->
    OverFlow = get(over_hp_to_shield, []),
    New = lists:keystore(APos, 1, OverFlow, {APos, Val}),
    put(over_hp_to_shield, New).
get_over_hp_to_shield(APos) ->
    OverFlow = get(over_hp_to_shield, []),
    list_util:keyfind(APos, OverFlow, 0).

clean_over_hp_to_shield() ->
    erase(over_hp_to_shield).

%% ----记录伤害溢出
save_cure_overflow(APos, Val) ->
    OverFlow = get(cure_overflow, []),
    New = lists:keystore(APos, 1, OverFlow, {APos, Val}),
    put(cure_overflow, New).

get_cure_overflow(APos) ->
    OverFlow = get(cure_overflow, []),
    list_util:keyfind(APos, OverFlow, 0).

clean_cure_overflow() ->
    erase(cure_overflow).

%% 存储在这次技能中，每个单位受到的伤害量, 用于触发一些被动效果
save_hurt_of_skill(TPos, Hurt) ->
    HurtList = get(hurt_of_skill, []),
    NewHurtList = lists:keystore(TPos, 1, HurtList, {TPos, Hurt}),
    put(hurt_of_skill, NewHurtList).

hurt_of_skill(TPos) ->
    HurtList = get(hurt_of_skill, []),
    list_util:keyfind(TPos, HurtList, 0).

clean_hurt_of_skill() ->
    erase(hurt_of_skill).

%% 存储受到伤害的值
save_be_hurt_of_effect(Pos, Hurt) ->
    put({effect_hurt, Pos}, Hurt).

be_hurt_of_effect(Pos) ->
    get({effect_hurt, Pos}, 0).

clean_be_hurt_of_effect(Pos) ->
    erase({effect_hurt, Pos}).

%% 保存在这个技能中是否触发了由于伤害大于某个值触发的事件
save_trigger_when_hurt_more_than(TPos) ->
    Old = get(trigger_when_hurt_more_than, []),
    put(trigger_when_hurt_more_than, [TPos | lists:delete(TPos, Old)]).

is_trigger_when_hurt_more_than(TPos) ->
    lists:member(TPos, get(trigger_when_hurt_more_than, [])).

clean_trigger_when_hurt_more_than() ->
    erase(trigger_when_hurt_more_than).

%% 获取buff的唯一id
next_buff_id() ->
    Old = get(combat_buff_id, 0),
    put(combat_buff_id, Old + 1),
    Old + 1.

clean_reduce_buff_list() ->
    erase(reduce_buff_list).

get_reduce_buff_list(Pos) ->
    list_util:keyfind(Pos, get(reduce_buff_list, []), []).

save_reduce_buff_list(Pos, Bids) ->
    put(reduce_buff_list, lists:keystore(Pos, 1, get(reduce_buff_list, []), {Pos, Bids})).

save_reduce_buff_num(TPos, Len) ->
    L = reduce_buff_num(),
    put(reduce_buff_num, lists:keystore(TPos, 1, L, {TPos, Len})).

clean_reduce_buff_num() ->
    erase(reduce_buff_num).

reduce_buff_num() ->
    get(reduce_buff_num, []).

get_reduce_buff_num(Pos) ->
    L = reduce_buff_num(),
    ?COMBAT_INFO("赫拉清buff计算 ~w",[L]),
    list_util:keyfind(Pos, L, 0).

%% 保存 round_begin_notify
save_last_round_begin_notify(Notify) ->
    put(last_round_begin_notify, Notify).

last_round_begin_notify() ->
    get(last_round_begin_notify).

%% 保存这次效果清的行动条
save_distance_cleared(Per) ->
    put(distance_cleared, Per).

distance_cleared() ->
    get(distance_cleared, 0).

clean_distance_cleared() ->
    erase(distance_cleared).

%% 保存本次技能临时加的命中
save_temporary_add_hit(Per) ->
    put(temporary_add_hit, Per).

get_temporary_add_hit() ->
    get(temporary_add_hit, 0).

clean_temporary_add_hit() ->
    erase(temporary_add_hit).

%% 压制设置
set_suppress(Flag) ->
    put(suppress, Flag).

get_suppress() ->
    get(suppress, 0).

%% 嫁祸buff缓存
save_impute_buff_list(Pos, List) ->
    put(impute_buff_list, impute_buff_list() ++ [{Pos, List}]).

clean_impute_buff_list() ->
    erase(impute_buff_list).

impute_buff_list() ->
    erase(impute_buff_list, []).


%% 伤害和治疗统计

get_hurt(Pos) ->
    get({hurt_statistics, Pos}, 0).

save_hurt(Pos, Hurt) ->
    put({hurt_statistics, Pos}, Hurt).

get_be_hurt(Pos) ->
    get({be_hurt_statistics, Pos}, 0).

save_be_hurt(Pos, BeHurt) ->
    put({be_hurt_statistics, Pos}, BeHurt).

get_curt(Pos) ->
    get({curt_statistics, Pos}, 0).

save_curt(Pos, Curt) ->
    put({curt_statistics, Pos}, Curt).

save_a_group_hurt(Hurt) ->
    OldHurt = get(a_group_hurt, 0),
    put(a_group_hurt, Hurt + OldHurt).

a_group_hurt() ->
    get(a_group_hurt, 0).

save_a_group_boss_hurt(Hurt) ->
    OldHurt = a_group_boss_hurt(),
    put(a_group_boss_hurt, Hurt + OldHurt).

a_group_boss_hurt() ->
    erase(a_group_boss_hurt, 0).

notice_end_soon_count() ->
    get(notice_end_soon_count, 0).

incr_notice_end_soon_count() ->
    Count = notice_end_soon_count(),
    put(notice_end_soon_count, Count + 1).

save_dead_monster(Bid) ->
    Old = get_dead_monsters(),
    put(dead_monsters, [Bid | Old]).

get_dead_monsters() ->
    get(dead_monsters, []).

%% 保存录像
save_replay({Code, Data}) ->
    save_replay(proto_lib:pack(Code, Data));
save_replay(Play) ->
    case combat_type() of 
        ?COMBAT_TYPE_ENDLESS -> pass;
        _ ->
            OriR = combat_replay(),
            put(combat_replay, [Play | OriR]) 
    end.

combat_replay() ->
    get(combat_replay, []).

%% 临时保存援护的数据
save_aid_info(TPos, APos, EffectBid, SkillId) ->
    List = get_aid_info(TPos),
    NewList = [{APos, EffectBid, SkillId} | List],
    AllAidInfo = lists:keystore(TPos, 1, get_all_aid_info(), {TPos, NewList}),
    ?COMBAT_INFO("save aid info ~w,~w,~w",[NewList,List, AllAidInfo]),
    put(aid_info, AllAidInfo).

get_all_aid_info() ->
    get(aid_info, []).

get_aid_info(TPos) ->
    case lists:keyfind(TPos, 1, get_all_aid_info()) of
        false -> [];
        {TPos, AidList} -> AidList
    end.

take_aid_info(TPos) ->
    case lists:keytake(TPos, 1, get_all_aid_info()) of
        false -> [];
        {value, {TPos, AidList}, NewAidInfo} ->
            put(aid_info, NewAidInfo),
            AidList
    end.

clean_aid_info() ->
    erase(aid_info).

is_no_cd() ->
    get(is_no_cd, false) =:= true.

set_no_cd(IsNoCd) ->
    put(is_no_cd, IsNoCd).

%% 临时加属性的播报先存着，在伤害后在生成这个播报
save_temporary_effect_play(EffectPlay) ->
    Old = get(temporary_effect_play,[]),
    put(temporary_effect_play, Old ++ [EffectPlay]).

temporary_effect_play() ->
    erase(temporary_effect_play, []).

save_bless_ally_pos(BlessAllyPos) ->
    put(bless_ally_pos, BlessAllyPos).

%% 保存这场战斗有庇佑技能的位置
bless_ally_pos() ->
    get(bless_ally_pos, []).

%% 保存实时星数
get_star_info() -> get(combat_star_info, []).
save_star_info(StarInfo) -> put(combat_star_info, StarInfo).

%% 保存实时精灵cd
get_sprite_cd_info() -> get(combat_sprite_cd_info, []).
save_sprite_cd_info(StarInfo) -> put(combat_sprite_cd_info, StarInfo).

%% 保存全体血量均衡技能信息
get_hp_to_all_average(Pos) ->
    List = get(hp_to_all_average, []),
    lists:keyfind(Pos, 1, List).
clean_hp_to_all_average() -> erase(hp_to_all_average, []).
save_hp_to_all_average(Pos, Hp) ->
    List = get(hp_to_all_average, []),
    put(hp_to_all_average, lists:keystore(Pos, 1, List, {Pos, Hp})).



%% 保存使用技能这个效果的使用次数
use_skill_count({Pos, SkillId}) ->
    UseSkillCount = get(use_skill_count, []),
    list_util:keyfind({Pos, SkillId}, UseSkillCount, 0).

incr_use_skill_count(PosSkillId) ->
    UseSkillCount = get(use_skill_count, []),
    Old = list_util:keyfind(PosSkillId, UseSkillCount, 0),
    NewUseSkillCount = lists:keystore(PosSkillId, 1, UseSkillCount, {PosSkillId, Old + 1}),
    put(use_skill_count, NewUseSkillCount).

clean_use_skill_count() ->
    erase(use_skill_count).

save_disconnect_timer(TimeRef) ->
    put(disconnect_timer, TimeRef).

clean_disconnect_timer() ->
    case erase(disconnect_timer) of
        undefined -> ok;
        TimeRef ->
            erlang:cancel_timer(TimeRef)
    end.

%% 记录这波战斗开始的时间

save_wave_begin_time() ->
    put(wave_begin_time, date:unixtime()).

wave_begin_time() ->
    get(wave_begin_time, 0).

%% 记录复活次数
incr_revive_count() ->
    C = revive_count(),
    put(revive_count, C + 1).

revive_count() ->
    get(revive_count, 0).

%% 记录技能使用目标
add_skill_target(Target) ->
    put(skill_target_list, [Target | get_skill_target()]).

get_skill_target() ->
    get(skill_target_list, []).

clean_skill_target() ->
    erase(skill_target_list).

%% 平均等级
save_avg_lev(Group, Lev) ->
    put({avg_lev, Group}, Lev).

get_avg_lev(Group) ->
    get({avg_lev, Group}, 0).

%% 伤害加深
set_damage_deepened(Group, Val) ->
    put({damage_deepened, Group}, Val).

get_damage_deepened(Group) ->
    get({damage_deepened, Group}, 0).

%% 伤害减免
set_damage_reduction(Group, Val) ->
    put({damage_reduction, Group}, Val).

get_damage_reduction(Group) ->
    get({damage_reduction, Group}, 0).

%% 效果命中
set_effect_hit(Group, Val) ->
    put({effect_hit, Group}, Val).

get_effect_hit(Group) ->
    get({effect_hit, Group}, 0).

%% 效果抵抗
set_effect_dodge(Group, Val) ->
    put({effect_hit, Group}, Val).

get_effect_dodge(Group) ->
    get({effect_hit, Group}, 0).

%% 回合变量处理
init_round_var() ->
    put(round_var, #{}).

%% 获取回合变量
get_round_var(Key, DefVal) ->
    maps:get(Key, get(round_var, #{}), DefVal).

%% 设置回合变量
set_round_var(Key, Val) ->
    put(round_var, maps:put(Key, Val, get(round_var, #{}))).

%% 累计回合变化
acc_round_var(Key, AccVal) ->
    put(round_var, maps:put(Key, get_round_var(Key, 0) + AccVal, get(round_var, #{}))).

%% 获取变量
get_var(Key, DefVal) ->
    maps:get(Key, get(c_var, #{}), DefVal).

%% 设置变量
set_var(Key, Val) ->
    put(c_var, maps:put(Key, Val, get(c_var, #{}))).

%% 累计变化
acc_var(Key, AccVal) ->
    put(c_var, maps:put(Key, get_var(Key, 0) + AccVal, get(c_var, #{}))).

%% 阵法设置
set_formation(Group, {FormationType, FormationLev}) ->
    put({formation, Group}, {FormationType, FormationLev}).

%% 获取阵法
get_formation(Group) ->
    get({formation, Group}, {1, 1}).

%% 设置被动技能
set_passive_skills(Pos, Skills) ->
    put({passive, Pos}, Skills).

get_passive_skills(Pos) ->
    get({passive, Pos}, []).

%% 光环处理
set_group_halo(Group, Id) ->
    put({halo,Group}, Id).

get_group_halo(Group) ->
    get({halo,Group}, 0).

%% 神器属性
set_hallows_attr(Group, Attrs) ->
    put({hallows_attr,Group}, Attrs).

get_hallows_attr(Group) ->
    get({hallows_attr,Group}, 0).

%% 圣器回合统计
init_hallows_round(Group) ->
    put({hallows_round, Group}, 0).

inc_hallows_round() ->
    put({hallows_round, ?COMBAT_GROUP_A}, get_hallows_round(?COMBAT_GROUP_A) + 1),
    put({hallows_round, ?COMBAT_GROUP_B}, get_hallows_round(?COMBAT_GROUP_B) + 1).

get_hallows_round(Group) ->
    get({hallows_round, Group}, 0).

%% 战力获取
set_power(Group, Power) ->
    put({power, Group}, Power).

get_power(Group) ->
    get({power, Group}).

%% 最后治疗量
save_last_cure(Curt) ->
    put(last_cure, Curt).

get_last_cure() ->
    get(last_cure, 0).

%% 统计战斗成就数据
%% 统计每回合控制数据
get_a_control_info() -> get(a_control_info, []).
save_a_control_info(Round, Num) ->
    List = get_a_control_info(),
    put(a_control_info, lists:keystore(Round, 1, List, {Round, Num})).

%% 统计本场战斗己方神器眩晕次数
get_a_halo_dizzy_num() -> get(a_halo_dizzy_num, 0).
save_a_halo_dizzy_num(AddNum) ->
    Num = get(a_halo_dizzy_num, 0),
    put(a_halo_dizzy_num, AddNum + Num).
get_b_halo_dizzy_num() -> get(b_halo_dizzy_num, 0).
save_b_halo_dizzy_num(AddNum) ->
    Num = get(b_halo_dizzy_num, 0),
    put(b_halo_dizzy_num, AddNum + Num).

%% 统计a方人数比b方最大的差值
get_a_max_num_def() -> get(a_max_num_def, 0).
put_a_max_num_def(Num) ->
    OldNum = get(a_max_num_def, 0),
    case Num > OldNum of
        true -> put(a_max_num_def, Num);
        _ -> ok
    end.
get_b_max_num_def() -> get(b_max_num_def, 0).
put_b_max_num_def(Num) ->
    OldNum = get(b_max_num_def, 0),
    case Num > OldNum of
        true -> put(b_max_num_def, Num);
        _ -> ok
    end.

%% 统计a方每个技能击杀的人数
get_a_kill_info() -> get(a_kill_info, []).
put_a_kill_info(Num) ->
    L = get(a_kill_info, []),
    put(a_kill_info, [Num | L]).
get_b_kill_info() -> get(b_kill_info, []).
put_b_kill_info(Num) ->
    L = get(b_kill_info, []),
    put(b_kill_info, [Num | L]).

%% 统计a方中毒/流血/灼烧的伤害量
get_a_continue_hurt() -> get(a_continue_hurt, []).
put_a_continue_hurt(DotType, Num) ->
    L = get(a_continue_hurt, []),
    OldVal = list_util:keyfind(DotType, L, 0),
    put(a_continue_hurt, lists:keystore(DotType, 1, L, {DotType, OldVal + Num})).
get_b_continue_hurt() -> get(b_continue_hurt, []).
put_b_continue_hurt(DotType, Num) ->
    L = get(b_continue_hurt, []),
    OldVal = list_util:keyfind(DotType, L, 0),
    put(b_continue_hurt, lists:keystore(DotType, 1, L, {DotType, OldVal + Num})).

%% 统计a方复活次数
get_a_revive_count() -> get(a_revive_count, []).
put_a_revive_count(Type) ->
    L = get(a_revive_count, []),
    OldVal = list_util:keyfind(Type, L, 0),
    put(a_revive_count, lists:keystore(Type, 1, L, {Type, OldVal + 1})).
get_b_revive_count() -> get(b_revive_count, []).
put_b_revive_count(Type) ->
    L = get(b_revive_count, []),
    OldVal = list_util:keyfind(Type, L, 0),
    put(b_revive_count, lists:keystore(Type, 1, L, {Type, OldVal + 1})).

%% 统计a方复活次数
get_a_dodge_count() -> get(a_dodge_count, 0).
acc_a_dodge_count() ->
    Num = get(a_dodge_count, 0),
    put(a_dodge_count, Num + 1).
get_b_dodge_count() -> get(b_dodge_count, 0).
acc_b_dodge_count() ->
    Num = get(b_dodge_count, 0),
    put(b_dodge_count, Num + 1).

%% 统计a方反伤击杀次数
get_anti_kill_count() -> get(a_anti_kill_count, 0).
acc_anti_kill_count() ->
    Num = get(a_anti_kill_count, 0),
    put(a_anti_kill_count, Num + 1).
get_b_anti_kill_count() -> get(b_anti_kill_count, 0).
acc_b_anti_kill_count() ->
    Num = get(b_anti_kill_count, 0),
    put(b_anti_kill_count, Num + 1).

%% 统计a方神器击杀次数
get_halo_kill_count() -> get(a_halo_kill_count, 0).
acc_halo_kill_count() ->
    Num = get(a_halo_kill_count, 0),
    put(a_halo_kill_count, Num + 1).
get_b_halo_kill_count() -> get(b_halo_kill_count, 0).
acc_b_halo_kill_count() ->
    Num = get(b_halo_kill_count, 0),
    put(b_halo_kill_count, Num + 1).

%% 统计a方精灵击杀次数
get_a_sprite_kill_count() -> get(a_sprite_kill_count, 0).
acc_a_sprite_kill_count() ->
    Num = get(a_sprite_kill_count, 0),
    put(a_sprite_kill_count, Num + 1).

%% 统计a方灼烧buff上限
get_a_fire_buff_num() -> get(a_fire_buff_num, 0).
put_a_fire_buff_num(Num) ->
    OldNum = get(a_fire_buff_num, 0),
    case Num > OldNum of
        true -> put(a_fire_buff_num, Num);
        _ -> ok
    end.
get_b_fire_buff_num() -> get(b_fire_buff_num, 0).
put_b_fire_buff_num(Num) ->
    OldNum = get(b_fire_buff_num, 0),
    case Num > OldNum of
        true -> put(b_fire_buff_num, Num);
        _ -> ok
    end.

%% 统计伙伴在一次回合内击杀总数
pop_who_use_skill() ->
    erase(who_use_skill).
get_who_use_skill() ->
    get(who_use_skill).
save_who_use_skill(Val) ->
    put(who_use_skill, Val).

%% 保存狼王在物连后清除buff数据
pop_del_all_group_buff() ->
    erase(del_all_group_buff).
save_del_all_group_buff(Val) ->
    put(del_all_group_buff, Val).

%% 保存中了海拉印记死亡的单位
save_death_mark_deads(Pos) ->
    Olds = get(death_mark_deads, []),
    put(death_mark_deads, [Pos | Olds]).
pop_death_mark_deads() ->
    erase(death_mark_deads, []).

%% 技能已选目标 管理
clean_skill_selected(Pos, SkillId) ->
    erase({skill_selected, Pos, SkillId}).

set_skill_selected(Pos, SkillId, Targets) ->
    put({skill_selected, Pos, SkillId}, Targets).

get_skill_selected(Pos, SkillId) ->
    get({skill_selected, Pos, SkillId}, []).

%% 设置当前选择目标技能
set_now_skill_select(SkillId) ->
    put(now_skill, SkillId).

get_now_skill_select() ->
    get(now_skill, 0).

save_hallow_refine_dps(Pos, Dps) ->
    L = get(hallow_refine_dps, []),
    put(hallow_refine_dps, lists:keystore(Pos, 1, L, {Pos, Dps})).
get_hallow_refine_dps(Pos) ->
    L = get(hallow_refine_dps, []),
    list_util:keyfind(Pos, L, 0).
clean_hallow_refine_dps() ->
    erase(hallow_refine_dps).

%% 临时伤害值
set_temp_be_hurt(Pos, Hurt) ->
    put({temp_be_hurt, Pos}, Hurt).

get_temp_be_hurt(Pos) ->
    get({temp_be_hurt, Pos}, 0).

%% 设置buff伤害
init_buff_be_hurt() ->
    erase(buff_be_hurt).

set_buff_be_hurt({APos, TPos}) ->
    put(buff_be_hurt, [{APos, TPos} | get(buff_be_hurt, [])]).

get_buff_be_hurt() ->
    get(buff_be_hurt, []).

pop_get_speed_pos_list() ->
    erase(get_speed_pos_list, []).

push_get_speed_pos_list(Pos) ->
    put(get_speed_pos_list, [Pos | pop_get_speed_pos_list()]).

%% ............
get(Key, Default) ->
    case get(Key) of
        undefined -> Default;
        V -> V
    end.

erase(Key, Default) ->
    case erase(Key) of
        undefined -> Default;
        V -> V
    end.
