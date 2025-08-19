%%%-------------------------------------------------------------------
%%% @author panhao
%%% @copyright (C) 2016, <COMPANY>
%%% @doc
%%%
%%% @end
%%% Created : 23. 十二月 2016 17:52
%%%-------------------------------------------------------------------
-module(combat_buff).

-include("combat.hrl").
-include("common.hrl").
-include("attr.hrl").
-include("skill.hrl").

%% API
-export([get_buff_list/1, gen_attr/1, add_buff/3, reduce_hurt_by_shield/3, enhance_by_buff/2,
    reduce_buff/3, reduce_impute_buff/3, impute_buff/3, impute_buff/2, reduce_buff_by_group/2, buff_plays/2, add_buff_list/3,
    enhance_by_buff_style/2, has_fetch_buff/1, fetch_buff/3, round_begin/0,
    attack_buff/2, normal_skill_id/1, passive_skill_id/1, hurt_add_by_buff/1, hurt_add_by_buff2/3,
    has_positive_buff/1, list_buff_result_type/2, calc_other_atk/1, calc_other_atk/2,
    calc_enchantment/3, add_buff_when_revive/1]).

-export([has_dizzy/1, has_silence/1, has_confusion/1, has_control_buff/1, has_negative_buff/1,
    has_taunt_shield/1, has_taunt/1, clean_buff_when_dead/1, clean_buff_when_next_wave/1,
    has_buff_by_group/2, get_buff_num/1, has_invincible/2, has_no_dead/1, has_forgotten/1,
    has_forgotten1/1, has_forgotten2/1, has_forgotten3/1,has_death_mark/1,
    has_blinding/1, has_forbidden_add_hp/1, has_forbidden_revive/1, has_sleep/1,has_shield/1,
    has_buff_by_style/2, buff_changed_distance/3, has_hidden/1, has_insight/1, has_immune/1, reduce_buff_by_group_all/2,
    has_dizzy_not_weak/1, all_buff_num_by_group/2, has_buff_by_group_round/2]).

-export([calc_anti_hurt/4, trigger_anti_attack/2, effect_curse/1, check_immune/2, calc_anti_and_reduction/2]).

-export([ghost_revive/1, clear_ghost_buff/1, has_ghost/1]).
-export([change_look_skill/2]).
-export([clear_remove_buff/2]).
-export([clear_remove_buff2/2]).
-export([calc_damage_mark_atk/1]).
-export([effect_crit_stamp/1]).
-export([clear_buff_by_use_skill/2]).
-export([clear_buff_by_use_skill/3]).

-define(MAX_BUFF_NUM, 100).   %% 一个单位能拥有的buff数量，不包括一些被动技能的buff（这个配置表控制）


%% @doc 获取buff列表 
get_buff_list(Pos) when is_integer(Pos) ->
    get_buff_list(combat_dict:object(Pos));
get_buff_list(#fight_object{buff_list = BuffList}) -> 
    BuffList.

%% @doc 获取加属性buff的所加属性, buff_result_type = change_attr加属性
-spec gen_attr(#fight_object{}) -> list().

gen_attr(#fight_object{buff_list = Buffs}) ->
    attr_of_buff(Buffs).


add_buff_list(Actor, Target, BuffId) when is_integer(BuffId)->
    add_buff_list(Actor, Target, [BuffId]);
add_buff_list(Actor, Target, BuffList) when is_list(BuffList)->
    lists:flatten([add_buff(Actor, Target, BuffBid) || BuffBid <- BuffList]).

%% @doc 复活时增加buff播报
-spec add_buff_when_revive(#fight_object{}) -> list().
add_buff_when_revive(#fight_object{pos = Pos, buff_list = BuffList}) ->
    [to_buff_play(Pos, CBuff, ?COMBAT_BUFF_ACTION_ADD_NO_SHOW, ?COMBAT_BUFF_CHANGE_HP, 0, ?false) || CBuff<- BuffList].

%% @doc 战斗效果加buff， 一个effect 只加了一个buff bid
%% 叠加是同一id进行叠加， 替换是同组的替换
-spec add_buff(Actor, TO, BuffBid) -> List when
    Actor::integer(),
    TO::#fight_object{} | integer(),
    BuffBid::integer(),
    List::[#buff_play{}].

add_buff(Actor, Target, BuffBid) when is_integer(Target) andalso is_integer(BuffBid) ->
    add_buff(Actor, combat_dict:object(Target), BuffBid);

add_buff(Actor, TO, BuffBid) ->
    case can_add_buff(TO, BuffBid) of
        true ->
            case def_add_control_buff(TO, BuffBid) of
                {true, BuffPlays} -> BuffPlays;
                _ ->
                    case skill_data:get_buff(BuffBid) of
                        #combat_buff_data{join_type = to_join} = BuffData  ->
                            add_buff_by_join(Actor, TO, BuffBid, BuffData);
                        #combat_buff_data{join_type = use_by_pro} = BuffData ->
                            add_buff_by_pro(Actor, TO, BuffBid, BuffData);
                        #combat_buff_data{join_type = to_replace} = BuffData ->
                            add_buff_by_replace(Actor, TO, BuffData);
                        #combat_buff_data{join_type = to_pass} ->
                            ?COMBAT_INFO("~w to pass buff ~w buff bid ~w",[Actor, TO#fight_object.pos, BuffBid]),
                            [];
                        undefined ->
                            ?ERR("buff bid not exist ~w",[BuffBid]),
                            []
                    end 
            end;
        false ->
            ?COMBAT_INFO("~w to add buff ~w buff bid ~w",[Actor, TO#fight_object.pos, BuffBid]),
            []
    end.

%% @doc 防御加控制buff, 负面控制buff
def_add_control_buff(TO = #fight_object{pos = Pos, buff_list = Buffs}, BuffBid1) ->
    case skill_data:get_buff(BuffBid1) of
        #combat_buff_data{positive_or_negative = negative} ->
            get_buff_effect(Buffs, negative_def_negative1, TO, Pos, BuffBid1);
        #combat_buff_data{positive_or_negative = control} ->
            get_buff_effect(Buffs, count_def_control, TO, Pos, BuffBid1);
        _ ->
            false 
    end.

get_buff_effect(Buffs, BuffResultType, TO, Pos, _BuffBid1) ->
    BuffList = sort_buffs(Buffs),
    case lists:keyfind(BuffResultType, #combat_buff.buff_result_type, BuffList) of
        false -> false;
        CBuff = #combat_buff{bid = BuffBid, buff_result = Result, hit_count = HitCount} ->
            Total = list_util:keyfind(hit_count, Result, 0),
            case Total - HitCount of
                1 ->
                    NewBuffs = lists:delete(CBuff, Buffs),
                    combat_dict:save_object(TO#fight_object{buff_list = NewBuffs}),
                    BuffPlay0 = to_buff_play(Pos, CBuff, ?COMBAT_BUFF_ACTION_SHOW),
                    BuffPlay = to_buff_play(Pos, CBuff#combat_buff{join_num = 0}, ?COMBAT_BUFF_ACTION_REMOVE),
                    {true, [BuffPlay0, BuffPlay]};
                N when N > 0 ->
                    NewCBuff = CBuff#combat_buff{hit_count = HitCount + 1},
                    NewBuffs = lists:keyreplace(BuffBid, #combat_buff.bid, Buffs, NewCBuff),
                    combat_dict:save_object(TO#fight_object{buff_list = NewBuffs}),
                    BuffPlay = to_buff_play(Pos, NewCBuff, ?COMBAT_BUFF_ACTION_EFFECTIVE),
                    {true, [BuffPlay]};
                _ ->
                    false
            end
    end.

%% @doc 驱散buff   1 增益 2减益 3 控制
-spec reduce_buff(TO::#fight_object{}, BuffStyle::1| 2| 3, Num::integer() | all) -> [#buff_play{}].

reduce_buff(TO, BuffStyle, Num) when is_integer(BuffStyle) ->
    reduce_buff(TO, [BuffStyle], Num);
reduce_buff(TO, BuffStyles, Num) when is_list(BuffStyles)->
    case buffs_can_reduce(TO, BuffStyles) of
        [] -> [];
        Buffs ->
            case Num of
                all ->
                    reduce_all_buff(TO, Buffs);
                _ ->
                    reduce_some_buff(TO, Buffs, Num)
            end
    end.

%% @doc 嫁祸驱散buff   只是比reduce_buff多返回了驱散的buff列表
-spec reduce_impute_buff(TO::#fight_object{}, BuffStyle::1| 2| 3, Num::integer() | all) -> [#buff_play{}].

reduce_impute_buff(TO, BuffStyle, Num) when is_integer(BuffStyle) ->
    reduce_impute_buff(TO, [BuffStyle], Num);
reduce_impute_buff(TO = #fight_object{buff_list = BuffList}, BuffStyles, Num) when is_list(BuffStyles)->
    case buffs_can_reduce(TO, BuffStyles) of
        [] -> {[], []};
        Buffs ->
            case Num of
                all ->
                    {Buffs, reduce_all_buff(TO, Buffs)};
                _ ->
                    case util:rand_list_n(Buffs, Num) of
                        [] -> {[], []};
                        CBuffs ->
                            NewBuffs = BuffList -- CBuffs,
                            NewTO = combat_util:calc_attr(TO#fight_object{buff_list = NewBuffs}),
                            combat_dict:save_object(NewTO),
%%                            Fun  = fun(#combat_buff{bid = BuffBid}, Acc) ->
%%                                case skill_data:get_buff(BuffBid) of
%%                                    #combat_buff_data{join_type = use_by_pro, group = Group} ->
%%                                        [Group | Acc];
%%                                    _ ->
%%                                        Acc
%%                                end
%%                            end,
%%                            BuffGroup = lists:foldl(Fun, [], CBuffs),
%%                            BuffPlays = reduce_buff_by_group_all(NewTO, BuffGroup),
                            {CBuffs, [to_buff_play(combat_util:pos(NewTO), CBuff#combat_buff{join_num = 0}, ?COMBAT_BUFF_ACTION_REMOVE) || CBuff <- CBuffs]}
                    end
            end
    end.

%% @doc 是否有增益buff
-spec has_positive_buff(Pos::integer()) -> true | false.

has_positive_buff(Pos) ->
    case combat_dict:object(Pos) of
        #fight_object{buff_list = Buffs} ->
            lists:keymember(positive, #combat_buff.positive_or_negative, Buffs);
        _ -> false
    end.




%% @doc 是否有buff可盗取
has_fetch_buff(Pos) ->
    BuffList = get_buff_list(Pos),
    ?COMBAT_INFO("has_fetch_buff==~w ~w", [Pos, BuffList]),
    lists:any(fun(#combat_buff{positive_or_negative = positive, is_show = true, buff_result = BuffResult}) -> not lists:keymember(fetch_buff, 1, BuffResult);(_) -> false end, BuffList).

%% 夺取目标身上 Num个增益buff

fetch_buff(AO, TO = #fight_object{buff_list = BuffList}, Num) ->
    {Positive, Other} = lists:partition(fun(#combat_buff{positive_or_negative = positive, is_show = true, buff_result = BuffResult}) -> 
                                                not lists:keymember(fetch_buff, 1, BuffResult);
                                            (_) -> false
                                        end, BuffList),

    {Fetched, RemainBuff} = list_util:split(Num, util:shuffle(Positive)),
    combat_dict:save_object(TO#fight_object{buff_list = RemainBuff ++ Other}),
    TBuffPlay = [to_buff_play(combat_util:pos(TO), CBuff#combat_buff{join_num = 0}, ?COMBAT_BUFF_ACTION_FETCH) || CBuff <- Fetched],

    ?COMBAT_INFO("fetch_buff===~w => ~w  buff_list=~w  Fetched=~w num = ~w", [AO#fight_object.pos, TO#fight_object.pos, BuffList, Fetched, Num]),

    %%
    NewFetched = modify_end_round(combat_util:combat_round(AO), combat_util:combat_round(TO), Fetched),
    {NewABuffList, ABuffPlay} = lists:foldl(fun(CB, {TmpBuffList, TmpBuffPlay}) ->
        {BuffList1, BuffPlay1} =  replace_buff(AO, TmpBuffList, CB),
        {BuffList1, TmpBuffPlay ++ BuffPlay1}
        end, {buffs(AO), []}, NewFetched),
    combat_dict:save_object(AO#fight_object{buff_list = NewABuffList}),
    TBuffPlay ++ ABuffPlay.

%% 嫁祸buff给敌方

impute_buff(TO, List) ->
    lists:flatten([impute_buff(Pos, TO, Buffs) || {Pos, Buffs} <- List]).
impute_buff(_Pos, _TO, []) -> [];
impute_buff(Pos, #fight_object{pos = TPos}, ImputeBuffs) ->
    TO = combat_dict:object(TPos),
    Fun = fun(CB = #combat_buff{bid = BuffBid}, Acc) ->
        case can_add_buff(TO, BuffBid) of
            true -> [CB | Acc];
            _ -> Acc
        end
    end,
    ImputeBuff = lists:foldl(Fun, [], ImputeBuffs),
    NewImputeBuff = modify_end_round(combat_util:combat_round(Pos), combat_util:combat_round(TO), ImputeBuff),
    {NewABuffList, BuffPlay2} = lists:foldl(fun(CB = #combat_buff{bid = BuffBid}, {TmpBuffList, TmpBuffPlay}) ->
        case skill_data:get_buff(BuffBid) of
            #combat_buff_data{join_type = to_replace} ->
                {BuffList1, BuffPlay1} =  replace_buff(TO, TmpBuffList, CB),
                {BuffList1, TmpBuffPlay ++ BuffPlay1};
            #combat_buff_data{join_type = use_by_pro} ->
                BuffPlays1 = [to_buff_play(combat_util:pos(TO), CB, ?COMBAT_BUFF_ACTION_ADD)],
                {TmpBuffList ++ [CB], TmpBuffPlay ++ BuffPlays1};
            #combat_buff_data{join_type = to_join, join_num = JoinNum} ->
                BidBuffList = [Buff || Buff = #combat_buff{bid = Bid} <- TmpBuffList, Bid =:= BuffBid],
                case length(BidBuffList) >= JoinNum andalso JoinNum > 0 of
                    true -> %% 当前相同bid buff已达上限 替换掉最旧的
                        [DelBuff | _] = lists:keysort(#combat_buff.end_round, BidBuffList),
                        BuffList1 = TmpBuffList ++ [CB],
                        BuffList2 = BuffList1 -- [DelBuff],
                        {BuffList2, TmpBuffPlay ++ [
                            to_buff_play(combat_util:pos(TO),DelBuff#combat_buff{join_num = 0}, ?COMBAT_BUFF_ACTION_REMOVE),
                            to_buff_play(combat_util:pos(TO),CB, ?COMBAT_BUFF_ACTION_ADD)
                        ]};
                    _ ->
                        BuffList1 = TmpBuffList ++ [CB],
                        BuffPlays1 = [to_buff_play(combat_util:pos(TO), CB, ?COMBAT_BUFF_ACTION_ADD)],
                        {BuffList1, TmpBuffPlay ++ BuffPlays1}
                end;
%%                BuffPlays1 = [to_buff_play(combat_util:pos(TO), CB, ?COMBAT_BUFF_ACTION_ADD)],
%%                {TmpBuffList ++ [CB], TmpBuffPlay ++ BuffPlays1};
            _ ->
                {BuffList1, BuffPlay1} =  replace_buff(TO, TmpBuffList, CB),
                {BuffList1, TmpBuffPlay ++ BuffPlay1}
        end
    end, {buffs(TO), []}, NewImputeBuff),
    ?DEBUG("新英雄技能调试,旧buff数量：~w， 增加的buff:~w, 新buff数量：~w", [length(buffs(TO)), NewImputeBuff, length(NewABuffList)]),
    NewTO = combat_util:calc_attr(TO#fight_object{buff_list = NewABuffList}),
    combat_dict:save_object(NewTO),
    BuffPlay2.
%%    BuffPlay ++ BuffPlay2.


%% 确保剩余回合数一致
modify_end_round(ARound, TRound, CombatBuffList) ->
    Modify = fun(CombatBuff = #combat_buff{end_round = EndRound}) ->
                CombatBuff#combat_buff{end_round = ARound + EndRound - TRound}
                end,
    [Modify(CB) || CB <- CombatBuffList].


%% @doc 根据group删buff
-spec reduce_buff_by_group(#fight_object{}, BuffGroup::integer()) -> [#buff_play{}].

reduce_buff_by_group(TO, BuffGroup) ->
    Buffs = buffs(TO),
    case lists:keyfind(BuffGroup, #combat_buff.group, Buffs) of
        false -> [];
        CBuff ->
            NewBuffs = lists:delete(CBuff, Buffs),
            NewTO = combat_util:calc_attr(TO#fight_object{buff_list = NewBuffs}),
            combat_dict:save_object(NewTO),
            [to_buff_play(combat_util:pos(NewTO), CBuff#combat_buff{join_num = 0}, ?COMBAT_BUFF_ACTION_REMOVE)]
    end.

reduce_buff_by_group_all(TO, BuffGroup) ->
    Buffs = buffs(TO),
    case [Buff || Buff = #combat_buff{group = Group}<- Buffs, lists:member(Group, BuffGroup)] of
        DelBuffs = [_|_] ->
            NewBuffs = Buffs -- DelBuffs,
            NewTO = combat_util:calc_attr(TO#fight_object{buff_list = NewBuffs}),
            combat_dict:save_object(NewTO),
            [to_buff_play(combat_util:pos(NewTO), CBuff#combat_buff{join_num = 0}, ?COMBAT_BUFF_ACTION_REMOVE) || CBuff <- DelBuffs];
        _ -> []
    end.

%% 持续伤害是在回合开始时候计算
round_begin() ->
    ?COMBAT_INFO("combat_buff_round_begin===="),
    combat_dict:init_buff_be_hurt(),
    combat_dict:erase_rand_begin_all_dps(),
    Objects = combat_util:all_objects(),
    [begin 
         clean_timeout_buff(combat_util:pos(AO)),
         HasInvincible = has_invincible_buff2(AO),
         Fun = fun(BuffT = #combat_buff{bid = Bid, group = Group}, Acc) ->
             case skill_data:get_buff(Bid) of
                #combat_buff_data{join_type = use_by_pro} ->
                     case lists:keyfind(Group, #combat_buff.group, Acc) of
                         #combat_buff{bid = OldBid} ->
                             Pro = skill_data:get_buff_pro(Bid),
                             Pro2 = skill_data:get_buff_pro(OldBid),
                             case Pro > Pro2 of
                                 true ->
                                     lists:keystore(Group, #combat_buff.group, Acc, BuffT);
                                 _ ->
                                     Acc
                             end;
                         _ ->
                             [BuffT | Acc]
                     end;
                 _ ->
                     [BuffT | Acc]
             end
         end,
         DoBuffs = lists:reverse(lists:foldl(Fun, [], buffs(AO))),
         ?COMBAT_INFO("~w deal_buff_when_round_begin ~w == ~w", [combat_util:pos(AO), DoBuffs, buffs(AO)]),
         lists:foreach(fun(CBuff) -> deal_buff_when_round_begin(CBuff, combat_util:pos(AO), HasInvincible) end, DoBuffs),
         ghost_revive(combat_dict:object(combat_util:pos(AO)))
     end || AO <- Objects],
    case combat_dict:pop_all_buff_play() of 
        BuffPlays = [#buff_play{target = Pos} | _] ->
            combat_effect:save_buff_play(0, ?NORMAL_SKILL_ID, Pos, Pos, 0, BuffPlays, true);
        _ -> skip 
    end,
    case combat_dict:get_buff_be_hurt() of 
        HurtPosList = [_ | _] ->
            [combat_util:trigger_passive_skill(K, D, after_be_hurt)|| {D, K} <- HurtPosList];
        _ -> pass 
    end,
    [combat_util:trigger_passive_skill(Pos2, Pos2, after_play_all) || Pos2 <- combat_dict:all(), not combat_util:is_dead(Pos2)],

    L = combat_dict:get_rand_begin_all_dps(),
    case lists:sum([AllDpsTemp || {PosTemp, AllDpsTemp} <- L, combat_target:is_b(PosTemp)]) > 0 of
        true ->
            [combat_util:trigger_passive_skill(Pos2, Pos2, when_rand_begin_buff_dps) || Pos2 <- combat_dict:all_a(), not combat_util:is_dead(Pos2)];
        _ ->
            skip
    end,
    case lists:sum([AllDpsTemp || {PosTemp, AllDpsTemp} <- L, combat_target:is_a(PosTemp)]) > 0 of
        true ->
            [combat_util:trigger_passive_skill(Pos2, Pos2, when_rand_begin_buff_dps) || Pos2 <- combat_dict:all_b(), not combat_util:is_dead(Pos2)];
        _ ->
            skip
    end,
    combat_dict:erase_rand_begin_all_dps(),

    case combat_dict:get_rand_begin_deads() of
        DelList = [_|_] ->
            combat_util:special_cond_revive(DelList),
            [combat_util:trigger_passive_skill(D, K, when_dead)|| {D, K} <- DelList],
            [[combat_util:trigger_passive_skill(OPos, when_other_dead_once) || OPos <- combat_target:other(DPos)] || {DPos, _} <- DelList],
            [[combat_util:trigger_passive_skill(OPos, when_ally_dead) || OPos <- combat_target:other_ally(DPos)] || {DPos, _} <- DelList],
            [[combat_util:trigger_passive_skill(OPos, limit_pos_all_dead) || OPos <- combat_target:other_ally(DPos)] || {DPos, _} <- DelList],
            [[combat_util:trigger_passive_skill(OPos, after_ally_kill_enemy) || OPos <- combat_target:other_ally(KPos)] || {_, KPos} <- DelList],
            [[combat_util:trigger_passive_skill(OPos, after_all_ally_kill_enemy) || OPos <- combat_target:all_alive_enemy_object(Pos1)] || Pos1 <- combat_dict:pop_death_mark_deads()],
            [[combat_util:trigger_passive_skill(OPos, when_other_dead) || OPos <- combat_target:other(DPos)] || {DPos, _} <- DelList];
        _ ->
            skip
    end.

clean_buff_when_next_wave(BuffList) ->
    lists:filter(fun is_save_when_next_wave/1, BuffList).

is_save_when_next_wave(#combat_buff{bid = Bid, wave = Wave}) ->
    #combat_buff_data{clean_next_wave = CleanNum} = skill_data:get_buff(Bid),
    Wave + CleanNum >= combat_dict:get_wave_count().



%% @doc 使用护盾减少伤害, 如果护盾被打破，会有个buffplays 告诉客户端哪个buff被移除了
%% 是不是护盾是看效果参数里面有没 add_shield，目前 护盾的效果类型没有用到
-spec reduce_hurt_by_shield(#fight_object{}, #fight_object{}, Hurt::integer()) -> {Hurt1::integer(), [#buff_play{}]}.

reduce_hurt_by_shield(_AO, _TO, 0) -> {0, []};
reduce_hurt_by_shield(AO, Object = #fight_object{pos = Pos, buff_list = Buffs}, Hurt) ->
    {NewBuffs, Hurt1, BuffPlays} = reduce_hurt_by_shield_(AO, Pos, sort_buffs(Buffs), Hurt),
    combat_dict:save_object(Object#fight_object{buff_list = NewBuffs}),
    {Hurt1, BuffPlays}.

%% @doc 如果单位身上有特定buff，增强效果

enhance_by_buff(_Object, {}) -> 0;
enhance_by_buff(Object, {BuffGroup, Per}) ->
    enhance_by_buff(Object, {BuffGroup, Per, ?false});
enhance_by_buff(Object, {BuffGroup, Per, IsByBuffNum}) ->
    case buff_num_by_group(Object, BuffGroup) of
        0 -> 0;
        Num ->
            util:if_true(IsByBuffNum =:= ?true, Per * Num, Per)
    end.

enhance_by_buff_style(_TO, {}) -> 0;
enhance_by_buff_style(Object, {Styles0, Per, IsByBuffNum}) ->
    Styles = util:if_true(is_integer(Styles0), [Styles0], Styles0),
%%    Styles1 = [style_int_to_atom(S) || S <- Styles],
    case buff_num_by_style(Object, Styles) of
        0 -> 0;
        Num ->
            util:if_true(IsByBuffNum =:= ?true, Per * Num, Per)
    end.

%% @doc 如果单位身上有X个特定buff，伤害加深
%% 处理森林印记Buff 在buff满3个的时候会触发伤害加深
hurt_add_by_buff(Object) ->
    hurt_add_by_buff(Object, 3717).

hurt_add_by_buff(#fight_object{buff_list = BuffList}, Group) ->
    GroupList = [CBuff || CBuff = #combat_buff{group = G} <- BuffList, G =:= Group],
    case length(GroupList) of
        0 -> 0;
        Num ->
            [#combat_buff{buff_result = BuffResult} | _] = sort_buffs(GroupList),
            case lists:keyfind(res, 1, BuffResult) of
                {_, NeedNum, Val} when Num >= NeedNum ->
                    -(Val);
                _ ->
                    0
            end
    end;
hurt_add_by_buff(_Object, _) -> 0.


%% @doc 如果单位身上特定buff, 对方有特定buff，伤害加深
hurt_add_by_buff2(#fight_object{buff_list = BuffList1}, TO, SkillId) ->
    IsNormalSkill = skill_lib:is_normal_skill(SkillId),
    Fun = fun(#combat_buff{buff_result = Result}, Acc) ->
        Acc1 = 
        case lists:keyfind(add_res_with_buff, 1, Result) of
            {_, Group, Res} ->
                case has_buff_by_group(TO, Group) of
                    true -> Res + Acc;
                    _ -> Acc
                end;
            _ -> Acc
        end,
        case lists:keyfind(skill_dam, 1, Result)  of 
            {_, Dam} when IsNormalSkill =:= false -> Acc1 + Dam;
            _ -> Acc1 
        end
    end,
    lists:foldl(Fun, 0, BuffList1).

style_int_to_atom(1) -> positive;
style_int_to_atom(2) -> negative;
style_int_to_atom(3) -> control;
style_int_to_atom(4) -> change_skill_cd;
style_int_to_atom(5) -> change_distance;
style_int_to_atom(6) -> dark_hurt.

style_atom_to_int(positive) -> 1;
style_atom_to_int(negative) -> 2;
style_atom_to_int(control) -> 3;
style_atom_to_int(change_skill_cd) -> 4;
style_atom_to_int(change_distance) -> 5;
style_atom_to_int(dark_hurt) -> 6.

has_control_buff(#fight_object{pos = _Pos, buff_list = BuffList}) ->
    ?COMBAT_INFO("~w===has_control_buff===~w", [_Pos, [Bid || #combat_buff{bid = Bid} <- BuffList]]),
    has_control_buff([Bid || #combat_buff{bid = Bid} <- BuffList]);
has_control_buff(BuffBid) when is_integer(BuffBid) ->
    has_control_buff([BuffBid]);
has_control_buff(BuffList) ->
    lists:any(fun is_control_buff/1, BuffList).

is_control_buff(BuffBid) ->
    #combat_buff_data{positive_or_negative = BuffStyle} = skill_data:get_buff(BuffBid),
    BuffStyle =:= control.

%% @doc 用于计算维纳斯的均衡护盾免伤百分比
-spec calc_anti_and_reduction(integer(), integer()) -> integer().
calc_anti_and_reduction(TPos, Hurt) ->
    Object = combat_dict:object(TPos),
    BuffList = sort_buffs( buffs(Object)),
    case [Buff||Buff = #combat_buff{buff_result_type = BuffType} <- BuffList, BuffType == anti_and_reduction] of
        [#combat_buff{buff_result = Result}|_] ->
            Per = list_util:keyfind(reduction_per, Result, ?BASE_DATA),
            trunc(Hurt * Per / ?BASE_DATA);
        _ ->
            Hurt
    end.

%% @doc 计算反伤
%% todo 增加一个字段Hurt2 用于计算维纳斯的均衡护盾反伤
-spec calc_anti_hurt(integer(), integer(), integer(), integer()) -> {[#buff_play{}], IsDead::true | false}.

calc_anti_hurt(_APos, TPos, _Hurt, _Hurt2) when TPos >= 30 ->
    {[], false};
calc_anti_hurt(APos, TPos, Hurt, Hurt2) ->
    Object = combat_dict:object(APos),
    %% 被打死的那一次攻击不触发反伤
    case combat_util:is_dead(Object) of
        true -> {[], false};
        false ->
            do_calc_anti_hurt(TPos, Hurt, Hurt2, sort_buffs([Buff || Buff = #combat_buff{buff_result_type = Type} <- buffs(Object), Type =/= anti_hurt_self] ++ [Buff || Buff = #combat_buff{buff_result_type = anti_hurt_self} <- buffs(combat_dict:object(TPos))]))
    end.

%% @doc 计算圣光结界
-spec calc_enchantment(integer(), integer(), integer()) -> {[#buff_play{}], IsDead::true | false}.
calc_enchantment(APos, TPos, Hurt) ->
    #fight_object{buff_list = BuffList1} = combat_dict:object(APos),
    BuffList = sort_buffs(BuffList1),
    case [Buff||Buff = #combat_buff{buff_result_type = BuffType} <- BuffList, BuffType == enchantment] of
        [CombatBuff = #combat_buff{actor = _Actor}|_] ->
            OtherAlly = combat_target:other_ally(APos),
            Num = length([Pos || Pos <- combat_target:other_ally(APos), has_enchantment(combat_dict:object(Pos))]),
            Hurt2 = erlang:trunc(Hurt / (Num + 1)),
            Fun = fun(Pos, {Acc1, Acc2}) ->
                IsDead = combat_effect:deduct_hp(Pos, Hurt2),
                IsDead2 = util:atom_to_int(IsDead),
                combat_dict:set_buff_be_hurt({TPos, Pos}),
                combat_statistics:add_hurt(TPos, Pos, Hurt2),
                BuffPlay = to_buff_play(Pos, CombatBuff, ?COMBAT_BUFF_ACTION_EFFECTIVE, ?COMBAT_BUFF_CHANGE_HP, -Hurt2, IsDead2),
                case IsDead of
                    true ->
                        {[BuffPlay | Acc1], [{Pos, TPos} | Acc2]};
                    false ->
                        {[BuffPlay | Acc1], Acc2}
                end
            end,
            {BuffPlays, DeadList} = lists:foldl(Fun, {[],[]}, OtherAlly),
            {Hurt2, BuffPlays, DeadList};
        _ ->
            {Hurt, [], []}
    end.

%% 判断触发反击，用普通攻击打

trigger_anti_attack(APos, TPos) ->
    Object = #fight_object{buff_list = Buffs} = combat_dict:object(APos),
    case combat_util:is_dead(Object) orelse has_dizzy(Object) orelse has_sleep(Object) of
        true -> pass;
        false ->
            case lists:keyfind(anti_attack, #combat_buff.buff_result_type, Buffs) of
                false -> ok;
                CombatBuff = #combat_buff{probability = Pro} ->
                    case rand:uniform(?BASE_DATA) < Pro of
                        true ->
                            %% 客户端表现需要根据buff播报飘字，在这个地方加个buff播报
                            BuffPlays = [to_buff_play(APos, CombatBuff, ?COMBAT_BUFF_ACTION_SHOW)],
                            combat_effect:save_buff_play(0, 0, APos, TPos, 0, BuffPlays),
                            do_trigger_anti_attack(Object, TPos);
                        false ->
                            pass
                    end
            end
    end.



%% @doc 是否有减益buff
-spec has_negative_buff(Pos::integer()) -> true | false.

has_negative_buff(Pos) ->
    case combat_dict:object(Pos) of
        #fight_object{buff_list = Buffs} ->
            lists:keymember(negative, #combat_buff.positive_or_negative, Buffs);
        _ -> false
    end.

buff_plays(Pos, BuffList) ->
    [to_buff_play(Pos, CombatBuff, ?COMBAT_BUFF_ACTION_ADD) || CombatBuff <- BuffList].
%% @doc 有些buff死亡不清除

clean_buff_when_dead(BuffList) ->
    [CBuff || CBuff = #combat_buff{clean_when_dead = false} <- BuffList].

has_buff_by_group(Pos, Group) when is_integer(Pos) ->
    has_buff_by_group(combat_dict:object(Pos), Group);
has_buff_by_group(#fight_object{buff_list = BuffList}, Group) when is_integer(Group) ->
    lists:keymember(Group, #combat_buff.group, BuffList);
has_buff_by_group(FO, GroupList) when is_list(GroupList) ->
    lists:any(fun(GId) -> has_buff_by_group(FO, GId) end, GroupList).

has_buff_by_group_round(Pos, Group) when is_integer(Pos) ->
    has_buff_by_group_round(combat_dict:object(Pos), Group);
has_buff_by_group_round(#fight_object{buff_list = BuffList}, Group) ->
    case lists:keyfind(Group, #combat_buff.group, BuffList) of
        #combat_buff{end_round = EndRound, bid = BuffBid} ->
            case skill_data:get_buff(BuffBid) of
                #combat_buff_data{duration = Duration}  ->
                    max(0, (combat_dict:action_count() + Duration) - EndRound);
                _ ->
                    0
            end;
        _ ->
            0
    end.


%% @doc 是否有增益，减益，控制类buff
-spec has_buff_by_style(#fight_object{} | list(), [1 | 2 | 3]) -> true | false.

has_buff_by_style(FO = #fight_object{}, Styles) ->
    buff_num_by_style(FO, Styles) =/= 0;
has_buff_by_style(Bids, Styles) ->
    lists:any(fun(BuffBid) -> 
                #combat_buff_data{positive_or_negative = S} = skill_data:get_buff(BuffBid),
                lists:member(style_atom_to_int(S), Styles)
        end, Bids).

buff_num_by_bid(#fight_object{buff_list = BuffList}, Bid) ->
    length([CBuff || CBuff = #combat_buff{bid = B} <- BuffList, B =:= Bid]).

all_buff_num_by_group(Pos, Group) when is_integer(Pos) ->
    #fight_object{buff_list = BuffList} = combat_dict:object(Pos),
    lists:sum([util:if_true(is_integer(Num), Num, 0) || #combat_buff{group = G, join_num = Num} <- BuffList, G =:= Group]).
buff_num_by_group(#fight_object{buff_list = BuffList}, Group) ->
    length([CBuff || CBuff = #combat_buff{group = G} <- BuffList, G =:= Group]).

buff_num_by_style(#fight_object{buff_list = BuffList}, Styles) ->
    length([CBuff || CBuff = #combat_buff{positive_or_negative = S} <- BuffList, lists:member(style_atom_to_int(S), Styles)]).

%% @doc 身上所有buff个数

get_buff_num(#fight_object{buff_list = BuffList}) ->
    length(BuffList).

%% @doc 计算额外一次伤害(感电)
-spec calc_other_atk(integer()) -> [#buff_play{}].
calc_other_atk(TPos) ->
    #fight_object{buff_list = BuffList1} = combat_dict:object(TPos),
    BuffList = sort_buffs(BuffList1),
    AllAntiHurt = lists:foldl(
        fun(#combat_buff{buff_result_type = BuffType, buff_result = BuffResult, actor = Actor}, Acc) ->
            case BuffType of
                other_atk ->
                    AntiHurt = util:abs(list_util:keyfind(add_hp, BuffResult, 0)),
                    combat_statistics:add_hurt(Actor, TPos, AntiHurt),
                    combat_dict:set_buff_be_hurt({Actor, TPos}),
                    Acc + AntiHurt;
                _ ->
                    Acc
            end
        end,
        0,
        BuffList
    ),
    case AllAntiHurt > 0 of
        true ->
            FirstBuff = hd([Buff || Buff = #combat_buff{buff_result_type = other_atk} <- BuffList]),
            IsDead = combat_effect:deduct_hp(TPos, AllAntiHurt),
            IsDead2 = util:atom_to_int(IsDead),
            BuffPlay = to_buff_play(TPos, FirstBuff, ?COMBAT_BUFF_ACTION_EFFECTIVE, ?COMBAT_BUFF_CHANGE_HP, -AllAntiHurt, IsDead2),
            [BuffPlay];
        false ->
            []
    end.
%% @doc 暴击印记处理
-spec effect_crit_stamp(integer()) -> [#buff_play{}].
effect_crit_stamp(TPos) ->
    ObjectT = #fight_object{buff_list = BuffList} = combat_dict:object(TPos),
    case [Buff||Buff = #combat_buff{buff_result_type = BuffType} <- BuffList, BuffType == crit_stamp] of
        L = [CombatBuff = #combat_buff{actor = Actor, buff_result = BuffResult} | Other] ->
            Hurt = util:abs(list_util:keyfind(add_hp, BuffResult, 0)),
            combat_statistics:add_hurt(Actor, TPos, Hurt),
            Fun = fun(CB = #combat_buff{actor = ActorT, buff_result = BuffResultT}, {Acc1, Acc2}) ->
                HurtT = util:abs(list_util:keyfind(add_hp, BuffResultT, 0)),
                combat_statistics:add_hurt(ActorT, TPos, HurtT),
                {Acc1 + HurtT, Acc2 ++ [to_buff_play(TPos, CB#combat_buff{join_num = 0},?COMBAT_BUFF_ACTION_REMOVE)]}
            end,
            {OtherHurt, BuffPlays} = lists:foldl(Fun, {0, []}, Other),
            AllHurt = Hurt + OtherHurt,

            {AntiHurt, ReduceBuffPlays} = combat_buff:reduce_hurt_by_shield(none, ObjectT, AllHurt),

            IsDead = combat_effect:deduct_hp(TPos, AntiHurt),
            IsDead2 = util:atom_to_int(IsDead),

            Object = #fight_object{buff_list = BuffList2} = combat_dict:object(TPos),
            combat_dict:save_object(Object#fight_object{buff_list = BuffList2 -- L}),

            BuffPlay = to_buff_play(TPos, CombatBuff#combat_buff{join_num = 0},?COMBAT_BUFF_ACTION_REMOVE,?COMBAT_BUFF_CHANGE_HP, -AntiHurt, IsDead2),
            BuffPlays ++ [BuffPlay] ++ ReduceBuffPlays;
        _ ->
            []
    end.
%% @doc 计算额外一次伤害(反噬)
-spec calc_other_atk(integer(), physical | spells) -> [#buff_play{}].
calc_other_atk(APos, HurtType) ->       %% 反噬
    #fight_object{buff_list = BuffList1} = combat_dict:object(APos),
    BuffList = act_buffs(BuffList1),
    case [Buff||Buff = #combat_buff{buff_result_type = BuffType} <- BuffList, (BuffType == iron_maiden_spells andalso lists:member(spells, HurtType)) orelse (BuffType == iron_maiden_physical andalso lists:member(physical, HurtType)) orelse (BuffType == iron_maiden_all)] of
        L = [_ | _] ->
            Fun = fun(CombatBuff = #combat_buff{actor = Actor, buff_result = BuffResult}, Acc) ->
                AntiHurt = util:abs(list_util:keyfind(add_hp, BuffResult, 0)),
                combat_statistics:add_hurt(Actor, APos, AntiHurt),
                combat_dict:set_buff_be_hurt({Actor, APos}),
                IsDead = combat_effect:deduct_hp(APos, AntiHurt),
                IsDead2 = util:atom_to_int(IsDead),
                BuffPlay = to_buff_play(APos, CombatBuff, ?COMBAT_BUFF_ACTION_EFFECTIVE, ?COMBAT_BUFF_CHANGE_HP, -AntiHurt, IsDead2),
                [BuffPlay | Acc]
            end,
            BuffPlayLists = lists:foldl(Fun, [], L),
            combat_effect:save_buff_play(0, 0, APos, APos, 0, BuffPlayLists);
        _ ->
            []
    end.

%% @doc 辛西亚印记技能处理
-spec calc_damage_mark_atk(integer()) -> [#buff_play{}].
calc_damage_mark_atk(APos) ->
    #fight_object{buff_list = BuffList1} = combat_dict:object(APos),
    BuffList = sort_buffs(BuffList1),

    Fun = fun(CombatBuff = #combat_buff{buff_result_type = BuffType, actor = Actor, buff_result = BuffResult}, {NBuffList, NBuffPlays, Acc3}) ->
        case BuffType == damage_mark of
            true ->
                Hurt = util:abs(list_util:keyfind(damage_mark_hurt, BuffResult, 0)),

                ObjectT = combat_dict:object(APos),
                {AntiHurt, ReduceBuffPlays} = combat_buff:reduce_hurt_by_shield(none, ObjectT, Hurt),
                ?COMBAT_INFO("calc_damage_mark_atk  ~w HpChanged ~w=>~w",[APos, AntiHurt, ReduceBuffPlays]),
%%                combat_effect:reduce_hurt_play(APos, Hurt - AntiHurt),
%%                [combat_dict:push_buff_play(BP) || BP <- ReduceBuffPlays],

                IsDead = combat_effect:deduct_hp(APos, AntiHurt),
                IsDead2 = util:atom_to_int(IsDead),

                combat_statistics:add_hurt(Actor, APos, AntiHurt),

                NewAcc3 = util:if_true((Hurt - AntiHurt) > 0, Acc3 ++ [Hurt - AntiHurt], Acc3),

                case list_util:keyfind(remove_buff, BuffResult, false) of
                    true ->
                        BuffPlay = to_buff_play(APos, CombatBuff, ?COMBAT_BUFF_ACTION_REMOVE, ?COMBAT_BUFF_CHANGE_HP, -AntiHurt, IsDead2),
                        {NBuffList, [BuffPlay | NBuffPlays] ++ ReduceBuffPlays, NewAcc3};
                    _ ->
                        BuffPlay = to_buff_play(APos, CombatBuff, ?COMBAT_BUFF_ACTION_EFFECTIVE, ?COMBAT_BUFF_CHANGE_HP, -AntiHurt, IsDead2),
                        {[CombatBuff | NBuffList], [BuffPlay | NBuffPlays] ++ ReduceBuffPlays, NewAcc3}
                end;
            _ ->
                {[CombatBuff | NBuffList], NBuffPlays, Acc3}
        end
    end,
    {NewBuffList, BuffPlays, ReduceHurts} = lists:foldl(Fun, {[], [], []}, BuffList),
    Object = combat_dict:object(APos),
    combat_dict:save_object(Object#fight_object{buff_list = NewBuffList}),
    {BuffPlays, ReduceHurts}.
	
%% 攻击处理BUFF
%%attack_buff(APos, _TPos) when APos >= 30 ->
%%    [];
attack_buff(APos, TPos) ->
    clean_sleep_buff(APos, TPos) ++ attack_dizzy_buff(APos, TPos).

clean_sleep_buff(APos, Pos) ->
    Object = #fight_object{buff_list = BuffList} = combat_dict:object(Pos),
    {SleepBuff, Other} = lists:foldl(fun(Buff = #combat_buff{buff_result = [Ratio | T], buff_result_type = sleep}, {L1, L2}) ->
        case lists:keyfind(only_partner, 1, [Ratio | T]) of
            {only_partner, true} when APos >= 30 ->
                {L1, [Buff | L2]};
            _ ->
                case util:rand(1, ?BASE_DATA) =< Ratio of
                    true -> {[Buff | L1], L2};
                    _ -> {L1, [Buff#combat_buff{buff_result = T} | L2]}
                end
        end;
        (Buff = #combat_buff{buff_result_type = sleep}, {L1, L2}) -> {[Buff | L1], L2};
        (Buff, {L1, L2}) -> {L1, [Buff | L2]}
    end, {[], []}, BuffList),
    %% ?COMBAT_INFO("===========~w", [SleepBuff]),
    %% {SleepBuff, Other} = lists:partition(fun(#combat_buff{buff_result_type = BuffResultType}) -> BuffResultType =:= sleep end, BuffList),
    combat_dict:save_object(Object#fight_object{buff_list = Other}),
    [to_buff_play(Pos, CBuff#combat_buff{join_num = 0}, ?COMBAT_BUFF_ACTION_REMOVE) || CBuff <- SleepBuff].

%% 攻击眩晕效果
attack_dizzy_buff(APos, TPos) ->
    #fight_object{fight_attr = #attr{atk = A_Atk}} = combat_dict:object(APos),
    BObject = #fight_object{buff_list = BuffList1, fight_attr = #attr{atk = B_Atk}} = combat_dict:object(TPos),
    BuffList = sort_buffs(BuffList1),
    {BuffPlays, NewBuffList} = lists:foldl(fun(Buff = #combat_buff{buff_result = [X, Type, HurtRatio | T], buff_result_type = dizzy}, {L1, L2}) when is_integer(X) andalso is_integer(HurtRatio) ->
            case lists:keyfind(only_partner, 1, [X, Type, HurtRatio | T]) of
                {only_partner, true} when APos >= 30 ->
                    {L1, [Buff | L2]};
                _ ->
                    case X > 1 of
                        true ->
                            {L1, [Buff#combat_buff{buff_result = [X-1, Type, HurtRatio | T]} | L2]};
                        _ ->
                            Atk = util:if_true(Type =:= 1, A_Atk, B_Atk),
                            Hurt = round(Atk * HurtRatio / ?BASE_DATA),
                            IsDead = combat_effect:add_hp(BObject, -Hurt),
                            IsDead2 = util:atom_to_int(IsDead),
                            BuffPlay = to_buff_play(TPos, Buff, ?COMBAT_BUFF_ACTION_REMOVE, ?COMBAT_BUFF_CHANGE_HP, -Hurt, IsDead2),
                            {[BuffPlay | L1], L2}
                    end
            end;
        (Buff, {L1, L2}) -> {L1, [Buff | L2]} 
        end, {[], []}, BuffList),
    combat_dict:save_object(BObject#fight_object{buff_list = NewBuffList}),
    BuffPlays.

%% @doc 拉条buff影响拉条结果
buff_changed_distance(_FO, max, ?BASE_DATA) -> ?BASE_DATA;
buff_changed_distance(_FO, _, Per) when Per =< 0 ->
    Per;
buff_changed_distance(FO, _, Per) when Per > 0 ->
    case has_change_distance(FO) of
        false -> Per;
        {true, V} -> trunc(Per * (1 + V / ?BASE_DATA))
    end.

%% 普攻技能
normal_skill_id(#fight_object{buff_list = BuffList1}) ->
    BuffList = sort_buffs(BuffList1),
    case lists:keyfind(normal_skill, #combat_buff.buff_result_type, BuffList) of
        #combat_buff{buff_result = BuffResult} -> 
            list_util:keyfind(skill_id, BuffResult, 0);
        _ ->
            case lists:keyfind(change_look, #combat_buff.buff_result_type, BuffList) of
                #combat_buff{buff_result = BuffResult} ->
                    list_util:keyfind(normal_skill, BuffResult, 0);
                _ ->
                    0
            end
    end.

%% 被动技能
passive_skill_id(#fight_object{buff_list = BuffList}) ->
    lists:flatten([Result || #combat_buff{buff_result = Result, buff_result_type = passive_skill} <- BuffList]).

%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%%%%...................................................................

%% 除了禁止复活，其他buff死的时候不能加
can_add_buff(TO, BuffBid) ->
    case combat_util:is_dead(TO) of
        true ->
            case is_dead_add(BuffBid) of
                true ->
                    can_add_buff_(TO, BuffBid);
                false -> false
            end;
        false ->
            can_add_buff_(TO, BuffBid)
    end.

can_add_buff_(TO, BuffBid) ->
    case check_immune(TO, BuffBid) orelse check_skill_immune(TO, BuffBid) of
        false ->
            check_buff_num(TO, BuffBid);
        true ->
            false
    end.

%% 检测buff有没有超过上限
check_buff_num(TO, BuffBid) ->
    #combat_buff_data{join_type = JoinType, is_show = IsShow, group = Group, join_num = MaxNum} = skill_data:get_buff(BuffBid),
    case IsShow of
        false -> true;
        true ->
            case JoinType of
                to_join ->
                    case buff_num_by_bid(TO, BuffBid) >= MaxNum of 
                        true -> true; %% 采用的是替换最旧的 数量上不会增加
                        _ -> not is_buff_full(TO) 
                    end;
                use_by_pro ->
                    not is_buff_full(TO);
                to_replace ->
                    case buff_num_by_group(TO, Group) of
                        N when N > 0 -> true;
                        _ ->
                            not is_buff_full(TO)
                    end
            end
    end.

is_buff_full(TO) ->
    buff_num_need_show(TO) >= ?MAX_BUFF_NUM.

buff_num_need_show(#fight_object{buff_list = BuffList}) ->
    length([CBuff || CBuff = #combat_buff{is_show = true} <- BuffList]).

%% @doc 如果护盾不吸收伤害，则不加这个护盾buff
is_buff_valid(#combat_buff{buff_result_type = add_shield, buff_result = []}) ->
    false;
is_buff_valid(_CombatBuff) ->
    true.

%% 判断免疫,
%% true 表示免疫了，加不上buff
check_immune(TO, BuffBid) ->
    do_check_immune(TO#fight_object.buff_list, BuffBid).

do_check_immune([], _BuffBid) -> false;
do_check_immune([#combat_buff{buff_result_type = immune, buff_result = [{buff, BuffGroups}|_]} | T ], BuffBid) when is_list(BuffGroups) andalso is_integer(BuffBid) ->
    case lists:member(buff_group(BuffBid), BuffGroups) of
        true -> true;
        false ->
            do_check_immune(T, BuffBid)
    end;
do_check_immune([#combat_buff{buff_result_type = immune, buff_result = [{buff, BuffGroup}|_]} | T ], BuffBid) when is_integer(BuffBid) ->
    case BuffGroup =:= buff_group(BuffBid) of
        true -> true;
        false ->
            do_check_immune(T, BuffBid)
    end;
do_check_immune([#combat_buff{buff_result_type = immune, buff_result = StyleList} | T ], BuffBid) ->
    Style = immune_style(BuffBid),
    case lists:member(style_atom_to_int(Style), StyleList) of
        true -> true;
        false ->
            do_check_immune(T, BuffBid)
    end;
do_check_immune([_H | T], BuffBid) ->
    do_check_immune(T, BuffBid).

immune_style(BuffBid) when is_integer(BuffBid) ->
    buff_style(BuffBid);
immune_style(Atom) -> Atom.

check_skill_immune(#fight_object{passive_skills = PassiveSkills}, BuffBid) ->
    lists:keymember(70102, #skill_data.group, PassiveSkills) andalso is_limit_speed_buff(BuffBid).

is_limit_speed_buff(BuffBid) ->
    #combat_buff_data{buff_result = BuffResult} = skill_data:get_buff(BuffBid),
    case lists:keyfind(speed_per, 1, BuffResult) of 
        {_, Val} when is_integer(Val) andalso Val < 0 -> true;
        _ ->
            case lists:keyfind(speed, 1, BuffResult) of 
                {_, Val} when is_integer(Val) andalso Val < 0 -> true;
                _ -> false 
            end
    end.

buff_style(BuffBid) ->
    #combat_buff_data{positive_or_negative = IsPorN} = skill_data:get_buff(BuffBid),
    IsPorN.

buff_group(BuffBid) ->
    #combat_buff_data{group = Group} = skill_data:get_buff(BuffBid),
    Group.


%% 仅仅告诉客户端需要飘 buff飘字
%%notice_to_show(Actor, TO, BuffIdList) ->
%%    BuffDatas = [skill_data:get_buff(Id) || Id <- BuffIdList],
%%    CombatBuffList = [gen_combat_buff(Actor, TO, BuffD) || BuffD <- BuffDatas],
%%    notice_to_show(TO, CombatBuffList).

notice_to_show(TO, CombatBuffList) ->
    [to_buff_play(combat_util:pos(TO), CombatBuff, ?COMBAT_BUFF_ACTION_SHOW) || CombatBuff <- CombatBuffList].

%% 叠加buff，并且重新算object的属性
add_buff_by_join(Actor, TO, BuffBid, BuffData = #combat_buff_data{join_num = JoinNum, dot_type = DotType}) ->
    CombatBuff = gen_combat_buff(Actor, TO, BuffData),
    case is_buff_valid(CombatBuff) of
        true ->
            BuffList = buffs(TO),
            BidBuffList = [Buff || Buff = #combat_buff{bid = Bid} <- BuffList, Bid =:= BuffBid],
            case length(BidBuffList) >= JoinNum andalso JoinNum > 0 of
                true -> %% 当前相同bid buff已达上限 替换掉最旧的
                    [DelBuff | _] = lists:keysort(#combat_buff.end_round, BidBuffList),
                    BuffList1 = BuffList ++ [CombatBuff],
                    BuffList2 = BuffList1 -- [DelBuff],
                    TO1 = TO#fight_object{buff_list = BuffList2},

                    %% 统计加了多少个灼烧buff
                    combat_statistics:acc_fire_buff_num(TO#fight_object.pos, DotType, BuffList2),

                    TO2 = combat_util:calc_attr(TO1),
                    ?COMBAT_INFO("add buff by join replay buff ~w del_buff=~w",[BuffList1, DelBuff]),
                    combat_dict:save_object(TO2),
                    [
                     to_buff_play(combat_util:pos(TO),DelBuff#combat_buff{join_num = 0}, ?COMBAT_BUFF_ACTION_REMOVE),
                     to_buff_play(combat_util:pos(TO),CombatBuff, ?COMBAT_BUFF_ACTION_ADD)
                    ];
                _ ->
                    BuffList1 = BuffList ++ [CombatBuff],
                    %% 统计加了多少个灼烧buff
                    combat_statistics:acc_fire_buff_num(TO#fight_object.pos, DotType, BuffList1),

                    TO1 = TO#fight_object{buff_list = BuffList1},
                    TO2 = combat_util:calc_attr(TO1),
                    ?COMBAT_INFO("add buff by join new buff ~w",[BuffList1]),
                    combat_dict:save_object(TO2),
                    [to_buff_play(combat_util:pos(TO), CombatBuff, ?COMBAT_BUFF_ACTION_ADD)] 
            end;
        false ->
            []
    end.

%% 叠加buff，并且重新算object的属性
add_buff_by_pro(Actor, TO, _BuffBid, BuffData = #combat_buff_data{dot_type = DotType}) ->
    CombatBuff = gen_combat_buff(Actor, TO, BuffData),
    case is_buff_valid(CombatBuff) of
        true ->
            BuffList = buffs(TO),
            BuffList1 = BuffList ++ [CombatBuff],
            TO1 = TO#fight_object{buff_list = BuffList1},

            %% 统计加了多少个灼烧buff
            combat_statistics:acc_fire_buff_num(TO#fight_object.pos, DotType, BuffList1),

            TO2 = combat_util:calc_attr(TO1),
            ?COMBAT_INFO("add buff by pro new buff ~w",[BuffList1]),
            combat_dict:save_object(TO2),
            [to_buff_play(combat_util:pos(TO), CombatBuff, ?COMBAT_BUFF_ACTION_ADD)];
        false ->
            ?COMBAT_INFO("add buff by pro is_buff_valid ~w",[CombatBuff]),
            []
    end.
	%% 替换同组的buff
add_buff_by_replace(Actor, TO, BuffData) ->
    BuffList = buffs(TO),
    CombatBuff = gen_combat_buff(Actor, TO, BuffData),
    case is_buff_valid(CombatBuff) of
        true ->
            {BuffList1, BuffPlays} = replace_buff(TO, BuffList, CombatBuff),
            TO1 = TO#fight_object{buff_list = BuffList1},
            TO2 = combat_util:calc_attr(TO1),
            ?COMBAT_INFO("add buff by replace new buff ~w",[BuffList1]),
            combat_dict:save_object(TO2),
            BuffPlays;
        false -> 
            ?COMBAT_INFO("add buff by replace is_buff_valid ~w",[CombatBuff]),
            []
    end.

%% 替换buff, 对于同组的buff留下回合数长的buff
replace_buff(TO, BuffList, CombatBuff = #combat_buff{group = Group, end_round = EndRound, buff_result = BuffResult}) ->
    case lists:keyfind(Group, #combat_buff.group, BuffList) of
        false ->
            BuffPlays0 = [to_buff_play(combat_util:pos(TO),CombatBuff, ?COMBAT_BUFF_ACTION_ADD)],
            {BuffList ++ [CombatBuff], BuffPlays0};
        CombatBuff0 = #combat_buff{end_round = EndRound1} when EndRound > EndRound1 ->
            BuffPlays0 = [
                to_buff_play(combat_util:pos(TO),CombatBuff0#combat_buff{join_num = 0}, ?COMBAT_BUFF_ACTION_REMOVE),
                to_buff_play(combat_util:pos(TO),CombatBuff, ?COMBAT_BUFF_ACTION_ADD)
            ],
            {lists:keyreplace(Group, #combat_buff.group, BuffList, CombatBuff), BuffPlays0};
        CombatBuff0 = #combat_buff{end_round = EndRound, buff_result_type = add_shield, buff_result = BuffResult1} -> %% 回合相同 护盾判断值
            case list_util:keyfind(add_shield, BuffResult, 0) > list_util:keyfind(add_shield, BuffResult1, 0) of 
                true ->
                    BuffPlays0 = [
                                  to_buff_play(combat_util:pos(TO),CombatBuff0#combat_buff{join_num = 0}, ?COMBAT_BUFF_ACTION_REMOVE),
                                  to_buff_play(combat_util:pos(TO),CombatBuff, ?COMBAT_BUFF_ACTION_ADD)
                                 ],
                    {lists:keyreplace(Group, #combat_buff.group, BuffList, CombatBuff), BuffPlays0};
                _ ->
                    BuffPlays = notice_to_show(TO, [CombatBuff]),
                    {BuffList, BuffPlays}
            end;
        _ ->
            %% 虽然没有加buff，但是客户端需要飘buff的飘字，所以这个地方加上了 buffplay
            BuffPlays = notice_to_show(TO, [CombatBuff]),
            {BuffList, BuffPlays}
    end.


%% 驱散buff
reduce_all_buff(TO, Buffs) ->
    NewBuffs = buffs(TO) -- Buffs,
    NewTO = combat_util:calc_attr(TO#fight_object{buff_list = NewBuffs}),
    combat_dict:save_object(NewTO),
    [to_buff_play(combat_util:pos(NewTO), CBuff#combat_buff{join_num = 0}, ?COMBAT_BUFF_ACTION_REMOVE) || CBuff <- Buffs].

%% Num 表示清几个buff
reduce_some_buff(TO = #fight_object{buff_list = BuffList}, BuffsCanReduce, Num) ->
    case util:rand_list_n(BuffsCanReduce, Num) of
        [] -> [];
        CBuffs ->
            NewBuffs = BuffList -- CBuffs,
            NewTO = combat_util:calc_attr(TO#fight_object{buff_list = NewBuffs}),
            combat_dict:save_object(NewTO),
            [to_buff_play(combat_util:pos(NewTO), CBuff#combat_buff{join_num = 0}, ?COMBAT_BUFF_ACTION_REMOVE) || CBuff <- CBuffs]
    end.

to_buff_play(Target, CombatBuff, Action) ->
    IsDead = util:atom_to_int(combat_util:is_dead(Target)),
    to_buff_play(Target, CombatBuff, Action, 0, 0, IsDead).

to_buff_play(Target, CombatBuff = #combat_buff{buff_result_type = ResultType}, Action, ChangeType, ChangeValue, IsDead) ->
    RemainRound = case ResultType of
                      count_invincible ->
                          %% 无敌次数盾
                          invincible_remain_count(CombatBuff);
                      _ ->
                          max(0, CombatBuff#combat_buff.end_round - combat_util:combat_round(Target))
                  end,
    #buff_play{end_round = CombatBuff#combat_buff.end_round
        ,target = Target
        ,buff_bid = CombatBuff#combat_buff.bid
        ,remain_round = RemainRound
        ,action_type = Action
        ,change_type = ChangeType
        ,change_value = ChangeValue
        ,is_dead = IsDead
        ,id = CombatBuff#combat_buff.id
    }.

gen_combat_buff(Actor, TO, BuffData = #combat_buff_data{bid = BuffBid}) ->
    AddRound = combat_dict:get_round_var({Actor, BuffBid}, 0),
    ?COMBAT_INFO("gen_combat_buff = ~w, ~w, ~w ~w ~w", [Actor, BuffBid, AddRound, BuffData#combat_buff_data.duration, combat_util:combat_round(TO)]),
    CBuff = #combat_buff{id = combat_dict:next_buff_id()
                ,bid = BuffData#combat_buff_data.bid
                ,group = BuffData#combat_buff_data.group
                ,join_num = 1
                ,buff_result_type = BuffData#combat_buff_data.buff_result_type
                ,end_round = combat_util:combat_round(TO) + BuffData#combat_buff_data.duration + AddRound
                ,buff_result = gen_buff_result(Actor, TO, BuffData#combat_buff_data.buff_result)
                ,actor = Actor
                ,positive_or_negative  = BuffData#combat_buff_data.positive_or_negative
                ,can_reduce = BuffData#combat_buff_data.can_reduce
                ,lev = BuffData#combat_buff_data.lev
                ,probability = BuffData#combat_buff_data.probability
                ,clean_when_dead = BuffData#combat_buff_data.clean_when_dead
                ,is_show = BuffData#combat_buff_data.is_show
                ,wave = combat_dict:get_wave_count()
                ,group_pro = BuffData#combat_buff_data.group_pro
    },
    check_add_buff_with_speed(TO, CBuff),
    CBuff.

gen_buff_result(Actor, TO, BuffResult) ->
    gen_buff_result_(Actor, TO, BuffResult, []).

gen_buff_result_(_Actor, _TO, [], Result) -> 
    lists:reverse(Result);
gen_buff_result_(Actor, TO, [{Key, {by_other_ally_camp_type, Type, Val}} | T], Result) ->
    %% 加所有己方单位的攻击，Val是千分比的值
    PosList = combat_target:all_ally(Actor),
    Fun = fun(Pos, Acc) ->
        case  combat_dict:object(Pos) of
            #fight_object{camp_type = Type} when Actor =/= Pos andalso Pos < 30 -> Acc + 1;
            _ -> Acc
        end
    end,
    Num = lists:foldl(Fun, 0, PosList),
    case Num == 0 of
        true -> gen_buff_result_(Actor, TO, T, Result);
        _ -> gen_buff_result_(Actor, TO, T, [{Key, Val * Num} | Result])
    end;
gen_buff_result_(Actor, TO, [{Key, {all_ally_atk, Val}} | T], Result) ->
    %% 加所有己方单位的攻击，Val是千分比的值
    Atk = combat_effect:all_ally_atk(combat_util:pos(TO)),
    Val1 = trunc(Atk * Val / ?BASE_DATA),
    gen_buff_result_(Actor, TO, T, [{Key, Val1} | Result]);
gen_buff_result_(Actor, TO = #fight_object{pos = TPos, hp_max = TargetHpMax, hp = Hp}, [{add_shield, Param} | T], Result) ->
    #fight_object{hp_max = HpMax, fight_attr = FightAttr, lev = Lev} = combat_dict:object(Actor),
    ExtraPer = case lists:keyfind(hp_per, 1, Param) of
                   false -> 0;
                   {hp_per, Per} ->
                       C = trunc((TargetHpMax - Hp) / TargetHpMax * 1000 / Per),
                       list_util:keyfind(per, Param, 0) * C
               end,

    %% 跟目标的血量上限有关
    TargetPer = list_util:keyfind(target_hp_max, Param, 0),
    V1 = TargetHpMax * (TargetPer + ExtraPer),

    %% 跟施法者的属性有关
    V2 = lists:sum([attr_data:get_attr_val(FightAttr, AttrName) * (AttrPer + ExtraPer) || {AttrName, AttrPer} <- Param]),

    %% 跟伤害有关系
    HurtPer = list_util:keyfind(last_hurt, Param, 0),
    LastHurt = combat_dict:last_hurt_value(),
    V3 = LastHurt * HurtPer,

    %% 跟溢出的治疗量有关系
    CurePer = list_util:keyfind(cure_overflow, Param, 0),
    CureOverFlow = combat_dict:get_cure_overflow(TPos),
    V4 = CurePer * CureOverFlow,

    %% 跟等级有关
    LevPer = list_util:keyfind(lev, Param, 0),
    V5 = LevPer * Lev,

    %% 跟最后治疗量有关
    LastCurePer = list_util:keyfind(last_cure, Param, 0),
    LastCure = combat_dict:get_last_cure(),
    V6 = LastCurePer * LastCure,

    %% 跟最后溢出治疗量有关
    LastCurePer = list_util:keyfind(last_cure, Param, 0),
    LastCure = combat_dict:get_last_cure(),
    V6 = LastCurePer * LastCure,

    %% 跟溢出的治疗量有关系2
    OverHpPer = list_util:keyfind(over_hp_to_shield, Param, 0),
    OverHp = combat_dict:get_over_hp_to_shield(TPos),
    V7 = OverHpPer * OverHp,

    %% 跟施法者气血上限有关
    ActorMaxHpPer = list_util:keyfind(actor_max_hp_per, Param, 0),
    V8 = HpMax * ActorMaxHpPer,

    Val = (V1 + V2 + V3 + V4 + V6 + V7 + V8) div ?BASE_DATA + V5,
    ?COMBAT_INFO("站位:~w 溢出量:~w  溢出护盾值: ~w  护盾总值:~w",[TPos, OverHp, V7, Val]),
    ?COMBAT_INFO("add shield ~w,~w,~w,~w,~w,",[TargetHpMax, HpMax, TargetPer, ExtraPer, Val]),
    %% 加生命上限百分比的护盾
    case Val of
        0 -> gen_buff_result_(Actor, TO, T, Result);
        _ ->
            gen_buff_result_(Actor, TO, T, [{add_shield, Val} | Result])
    end;
%% 盾破了造成伤害，伤害为施法者攻击的 千分比
gen_buff_result_(Actor, TO, [{fake_buff} | T], Result) ->
    gen_buff_result_(Actor, TO, T, Result);
gen_buff_result_(Actor, TO, [{fake_buff, _} | T], Result) ->
    gen_buff_result_(Actor, TO, T, Result);
gen_buff_result_(Actor, TO, [{add_hurt, Param} | T], Result) ->
    ?COMBAT_INFO("add hurt ~w,~w",[Param, combat_effect:attack(Actor)]),
    Per = list_util:keyfind(atk, Param, 0),
    Val = trunc(combat_effect:attack(Actor) * Per / ?BASE_DATA),
    gen_buff_result_(Actor, TO,  T, [{add_hurt, Val} | Result]);
%% 伤害印记的伤害，伤害为施法者血量的 千分比
gen_buff_result_(Actor, TO, [{damage_mark_hurt, Param} | T], Result) ->
    ?COMBAT_INFO("damage_mark_hurt ~w,~w",[Param, combat_effect:hp_max(Actor)]),
    HpMaxPer = list_util:keyfind(hp_max, Param, 0),
    HpMaxVal = trunc(combat_effect:hp_max(Actor) * HpMaxPer / ?BASE_DATA),
    AtkPer = list_util:keyfind(atk, Param, 0),
    AtkVal = trunc(combat_effect:attack(Actor) * AtkPer / ?BASE_DATA),
    Val = HpMaxVal + AtkVal,
    gen_buff_result_(Actor, TO,  T, [{damage_mark_hurt, Val} | Result]);
%% 加血量跟施法者最大血量有关系
gen_buff_result_(Actor, TO, [{add_hp, {actor_max_hp_per, Per}} | T], Result) ->
    Val = trunc(combat_effect:hp_max(Actor) * Per / ?BASE_DATA),
    gen_buff_result_(Actor, TO,  T, [{add_hp, Val} | Result]);
gen_buff_result_(Actor, TO, [{add_hp, {atk, Per}} | T], Result) ->
    Val = trunc(combat_effect:attack(Actor) * Per / ?BASE_DATA),
    gen_buff_result_(Actor, TO,  T, [{add_hp, Val} | Result]);
gen_buff_result_(Actor, TO, [{add_hp, {max_hp_per, Per}} | T], Result) ->
    Val = trunc(combat_effect:hp_max(TO) * Per / ?BASE_DATA),
    gen_buff_result_(Actor, TO,  T, [{add_hp, Val} | Result]);
gen_buff_result_(Actor, TO, [{add_hp, {speed, Per}} | T], Result) ->
    Val = trunc(combat_effect:speed(Actor) * Per / ?BASE_DATA),
    gen_buff_result_(Actor, TO,  T, [{add_hp, Val} | Result]);

gen_buff_result_(Actor, TO, [{atk, {actor_atk, Per}} | T], Result) ->
    Val = trunc(combat_effect:base_attack(Actor) * Per / ?BASE_DATA),
    ?DEBUG("actor_atk:~w val=~w per=~w", [combat_effect:base_attack(Actor), Val, Per]),
    gen_buff_result_(Actor, TO,  T, [{atk, Val} | Result]);

gen_buff_result_(Actor, TO, [{atk, {target_atk, Per}} | T], Result) ->
    Val = trunc(combat_effect:base_attack(TO) * Per / ?BASE_DATA),
    ?DEBUG("actor_atk:~w val=~w per=~w", [combat_effect:base_attack(TO), Val, Per]),
    gen_buff_result_(Actor, TO,  T, [{atk, Val} | Result]);

gen_buff_result_(Actor, TO, [{speed ,{actor_speed, Per}} | T], Result) ->
    Val = trunc(combat_effect:base_speed(Actor) * Per / ?BASE_DATA),
    ?DEBUG("actor_atk:~w val=~w per=~w", [combat_effect:base_speed(Actor), Val, Per]),
    gen_buff_result_(Actor, TO,  T, [{speed, Val} | Result]);

gen_buff_result_(Actor, TO, [H | T], Result) ->
    gen_buff_result_(Actor, TO,  T, [H | Result]).

attr_of_buff(Buffs) ->
    Fun = fun(#combat_buff{bid = Bid, group = GroupId, buff_result = Result}, Acc) ->
        case skill_data:get_buff(Bid) of
            #combat_buff_data{join_type = use_by_pro, group_pro = Pro} ->
                case lists:keyfind(GroupId, 2, Acc) of
                    {OBid, GroupId, _OldResult} ->
                        #combat_buff_data{group_pro = OPro} = skill_data:get_buff(OBid),
                        Pro = skill_data:get_buff_pro(Bid),
                        case Pro > OPro of
                            true ->
                                lists:keystore(GroupId, 2, Acc, {Bid, GroupId, Result});
                            _ -> Acc
                        end;
                    false ->
                        [{Bid, GroupId, Result}|Acc]
                end;
            _ ->
                [{Bid, GroupId, Result}|Acc]
        end
    end,
    BuffResultsT = lists:foldl(Fun, [], Buffs),
    BuffResults = lists:flatten([Result || {_Bid, _GroupId, Result} <- BuffResultsT]),
%%    BuffResults = lists:flatten([Result || #combat_buff{buff_result = Result} <- Buffs]),
    [Attr || Attr = {Key, _V} <- BuffResults, lists:member(Key, attr_data:all_attr())].


buffs(#fight_object{buff_list = BuffList}) -> BuffList.

buffs_can_reduce(TO, StyleList) ->
    AtomStyles = [style_int_to_atom(S) || S <- StyleList],
    [CombatBuff || CombatBuff = #combat_buff{positive_or_negative = Style} <- buffs(TO),
        lists:member(Style, AtomStyles) andalso CombatBuff#combat_buff.can_reduce =:= can_reduce].


%% @doc 回合开始的时候处理buff

%% 免疫buff回合开始前清
deal_buff_when_round_begin(CBuff = #combat_buff{buff_result_type = immune}, Pos, _) when is_integer(Pos) ->
    AO = #fight_object{buff_list = OldList} = combat_dict:object(Pos),
    Round = combat_util:combat_round(AO),
    BuffPlay = case is_timeout_buff(CBuff, Round) of
                   true ->
                       Play = to_buff_play(Pos, CBuff, ?COMBAT_BUFF_ACTION_REMOVE),
                       AO1 = AO#fight_object{buff_list = lists:delete(CBuff, OldList)},
                       combat_dict:save_object(AO1),
                       Play;
                   false ->
                       to_buff_play(Pos, CBuff, ?COMBAT_BUFF_ACTION_EFFECTIVE)
               end,
    combat_dict:push_buff_play(BuffPlay);
deal_buff_when_round_begin(CBuff = #combat_buff{buff_result_type = range_hurt} = CBuff, Pos, _) when is_integer(Pos) ->
    [do_range_hurt(Pos, TPos, CBuff) || TPos <-  combat_target:range_pos(Pos)];
deal_buff_when_round_begin(#combat_buff{buff_result_type = continue_hurt} = CBuff, Pos, true) when is_integer(Pos) ->
    BuffPlay = to_buff_play(Pos, CBuff, ?COMBAT_BUFF_ACTION_EFFECTIVE, ?COMBAT_BUFF_CHANGE_HP, 0, ?false),
    combat_dict:push_buff_play(BuffPlay);
deal_buff_when_round_begin(Buff = #combat_buff{actor = Actor, bid = Bid, buff_result_type = continue_hurt, buff_result = BuffResult} = CBuff, Pos, false) when is_integer(Pos) ->
    ActorObject = #fight_object{lev = ActorLev} = combat_dict:object(Actor),
    Object = #fight_object{lev = Lev} = combat_dict:object(Pos),
    case combat_util:is_dead(Object) of
        true -> ok;
        false ->
            case list_util:keyfind(extra2, BuffResult, 0) of
                0 ->
                    ActorSpeed = combat_effect:speed(Actor),
                    Hp = list_util:keyfind(add_hp, BuffResult, 0),
                    HpPer = list_util:keyfind(hp_per, BuffResult, 0),
                    SpecialSkillHurt = special_skill_add_hurt(Buff, Pos),
                    SpeedPer = list_util:keyfind(add_hp_speed_per, BuffResult, 0),
                    SpeedPerLev = list_util:keyfind(add_hp_speed_per_lev_control, BuffResult, 0),
                    SpeedHurt = round(ActorSpeed * SpeedPer / 1000 + ActorLev * ActorSpeed * SpeedPerLev / 1000),
                    HpChanged = Hp + trunc(HpPer * combat_effect:hp(Object) / ?BASE_DATA) + SpecialSkillHurt + SpeedHurt,
                    HpAfterCure = case HpChanged > 0 of
                                      true ->
                                          %% 持续回血受被治疗效果的影响
                                          case has_forbidden_add_hp(Object) of
                                              true -> 0;
                                              false ->
                                                  max(0, trunc(HpChanged * (1 + combat_effect:to_percentage(combat_effect:cure(ActorObject) + combat_effect:be_cure(Object)))))
                                          end;
                                      false ->
                                          HpChanged
                                  end,

                    %% 不超过某个值，跟等级有关系
                    HpChanged00 = case list_util:keyfind(max_hp, BuffResult) of
                                     undefined ->
                                         HpAfterCure;
                                     {lev, Param} ->
                                         case HpAfterCure > 0 of
                                             true ->
                                                 max(trunc(Param * Lev), HpAfterCure);
                                             false ->
                                                 max(-trunc(Param * Lev), HpAfterCure)
                                         end;
                                     {atk, Param} ->
                                         Atk = combat_effect:attack(Actor),
                                         case HpAfterCure > 0 of
                                             true ->
                                                 max(trunc(Param * Atk), HpAfterCure);
                                             false ->
                                                 max(-trunc(Param * Atk), HpAfterCure)
                                         end
                                 end,

                    %% 持续伤害减免处理
                    HpChanged0 = case HpChanged00 < 0 of
                        true -> %% 受伤害类型 扣血的 ( Buff总伤害 * (1-min(0.6, 持续伤害减免/(持续伤害减免+800))))
                            Toughness = combat_effect:toughness(Object),
                            trunc(HpChanged00 * (1 - min(0.6, Toughness / (Toughness + 800))));
                        _ ->
                            HpChanged00 
                    end,
                    %% 判断护盾
                    %% 护盾,这个函数会改变Object
                    HpChanged0_1 = 
                    case HpChanged0 < 0 of
                        true ->
                            {HpChanged0_0, BuffPlays} = combat_buff:reduce_hurt_by_shield(none, Object, -HpChanged0),
                            ?COMBAT_INFO("reduce hurt by shield ~w HpChanged ~w=>~w",[BuffPlays, HpChanged0, HpChanged0_0]),
                            combat_effect:reduce_hurt_play(Pos, -HpChanged0 - HpChanged0_0),

                            [combat_dict:push_buff_play(BP) || BP <- BuffPlays],
                            -HpChanged0_0;
                        _ ->
                            HpChanged0 
                    end,
                    HpChanged1 = case HpChanged0_1 >= 0 of
                                     true -> HpChanged0_1;
                                     false ->
                                         -combat_effect:hurt_after_patience(Pos, -HpChanged0_1)
                                 end,


                    IsDead = combat_effect:add_hp(Pos, HpChanged1),

                    case HpChanged1 < 0 of
                        true ->
                            combat_dict:push_rand_begin_all_dps({Pos, -HpChanged1}),
                            combat_dict:set_buff_be_hurt({Actor, Pos}),
                            combat_statistics:add_hurt(Actor, Pos, max(0, -HpChanged1 + SpecialSkillHurt)),
                            #combat_buff_data{dot_type = DotType} = skill_data:get_buff(Bid),
                            IsA = combat_target:is_a(Actor),
                            if
                                DotType > 0, IsA -> combat_dict:put_a_continue_hurt(DotType, -HpChanged1);
                                DotType > 0 -> combat_dict:put_b_continue_hurt(DotType, -HpChanged1);
                                true -> ok
                            end;
                        false ->
                            combat_statistics:add_curt(Actor, Pos, HpChanged1)
                    end,

                    case IsDead of
                        true ->
                            combat_dict:push_rand_begin_deads({Pos, Actor});
                        _ -> ok
                    end,

                    IsDead2 = util:atom_to_int(IsDead),
                    BuffPlay = to_buff_play(Pos, CBuff, ?COMBAT_BUFF_ACTION_EFFECTIVE, ?COMBAT_BUFF_CHANGE_HP, HpChanged1, IsDead2),
                    combat_dict:push_buff_play(BuffPlay);
                HpChanged00 ->
                    %% 护盾,这个函数会改变TO
                    %% 持续伤害减免处理
                    HpChanged0 = case HpChanged00 < 0 of
                        true -> %% 受伤害类型 扣血的 ( Buff总伤害 * (1-min(0.6, 持续伤害减免/(持续伤害减免+800))))
                            Toughness = combat_effect:toughness(Object),
                            trunc(HpChanged00 * (1 - min(0.6, Toughness / (Toughness + 800))));
                        _ ->
                            HpChanged00 
                    end,
                    HpChanged = 
                    case HpChanged0 < 0 of
                        true ->
                            {HpChanged0_0, BuffPlays} = combat_buff:reduce_hurt_by_shield(none, Object, -HpChanged0),
                            combat_effect:reduce_hurt_play(Pos, -HpChanged0 - HpChanged0_0),
                            [combat_dict:push_buff_play(BP) || BP <- BuffPlays],
                            -HpChanged0_0;
                        _ ->
                            HpChanged0 
                    end,
                    IsDead = combat_effect:add_hp(Pos, HpChanged),
                    case HpChanged < 0 of
                        true ->
                            combat_dict:push_rand_begin_all_dps({Pos, -HpChanged}),
                            combat_dict:set_buff_be_hurt({Actor, Pos}),
                            combat_statistics:add_hurt(Actor, Pos, -HpChanged);
                        false -> 
                            combat_statistics:add_curt(Actor, Pos, HpChanged)
                    end,
                    case IsDead of
                        true ->
                            combat_dict:push_rand_begin_deads({Pos, Actor});
                        _ -> ok
                    end,
                    IsDead2 = util:atom_to_int(IsDead),
                    BuffPlay = to_buff_play(Pos, CBuff, ?COMBAT_BUFF_ACTION_EFFECTIVE, ?COMBAT_BUFF_CHANGE_HP, HpChanged, IsDead2),
                    combat_dict:push_buff_play(BuffPlay)
            end
    end;
deal_buff_when_round_begin(#combat_buff{buff_result_type = curse} = CBuff, Pos, true) when is_integer(Pos) ->
    %% 诅咒
    BuffPlay = to_buff_play(Pos, CBuff, ?COMBAT_BUFF_ACTION_EFFECTIVE, ?COMBAT_BUFF_CHANGE_HP, 0, ?false),
    combat_dict:push_buff_play(BuffPlay);
deal_buff_when_round_begin(#combat_buff{actor = Actor, buff_result_type = curse, buff_result = BuffResult, end_round = EndRound} = CBuff, Pos, false) when is_integer(Pos) ->
    %% 诅咒
    Object = #fight_object{round = Round} = combat_dict:object(Pos),
    case combat_util:is_dead(Object) of
        true -> ok;
        false ->
            case EndRound =< Round of
                true ->
                    %% 诅咒生效
                    case list_util:keyfind(add_hurt, BuffResult, 0) of
                        0 ->
                            ok;
                        Hurt0 ->
                            ?COMBAT_INFO("curse effect ~w,~w",[Pos, Hurt0]),
                            %% 判断护盾
                            %% 护盾,这个函数会改变TO
                            {Hurt0_1, BuffPlays} = combat_buff:reduce_hurt_by_shield(none, Object, Hurt0),
                            combat_effect:reduce_hurt_play(Pos, Hurt0_1 - Hurt0),
                            [combat_dict:push_buff_play(BP) || BP <- BuffPlays],

                            Hurt = combat_effect:hurt_after_patience(Pos, Hurt0_1),

                            IsDead = combat_effect:add_hp(Pos, -Hurt),
                            combat_statistics:add_hurt(Actor, Pos, Hurt),
                            case IsDead of
                                true ->
                                    combat_dict:push_rand_begin_deads({Pos, Actor});
                                _ -> ok
                            end,
                            combat_dict:push_rand_begin_all_dps({Pos, Hurt}),
                            IsDead2 = util:atom_to_int(IsDead),
                            BuffPlay = to_buff_play(Pos, CBuff, ?COMBAT_BUFF_ACTION_EFFECTIVE, ?COMBAT_BUFF_CHANGE_HP, -Hurt, IsDead2),
                            combat_dict:push_buff_play(BuffPlay)
                    end;
                false ->
                    %% 这个地方的buffplay 是让客户端的回合数减一
                    BuffPlay = to_buff_play(Pos, CBuff, ?COMBAT_BUFF_ACTION_EFFECTIVE, ?COMBAT_BUFF_CHANGE_HP, 0, ?false),
                    combat_dict:push_buff_play(BuffPlay)
            end
    end;
deal_buff_when_round_begin(#combat_buff{actor = Actor, buff_result_type = enchantment, buff_result = BuffResult, end_round = EndRound} = CBuff, Pos, _) when is_integer(Pos) ->
    %% 圣光结界
    Object = #fight_object{round = Round, hp_max = TargetHpMax} = combat_dict:object(Pos),
    case combat_util:is_dead(Object) of
        true -> ok;
        false ->
            case EndRound =< Round of
                true ->
                    %% 圣光结界生效
                    HpPer = list_util:keyfind(target_hp_max, BuffResult, 0),
                    AddHp1 = (TargetHpMax * HpPer) div ?BASE_DATA,
                    AtkPer = list_util:keyfind(per, BuffResult, 0),
                    AddHp2 = (combat_effect:attack(Actor) * AtkPer) div ?BASE_DATA,
                    AddHp = AddHp1 + AddHp2,
                    combat_effect:add_hp(Pos, AddHp),
                    combat_statistics:add_curt(Actor, Pos, AddHp),
                    case AddHp of
                        0 -> ok;
                        _ ->
                            BuffPlay = to_buff_play(Pos, CBuff, ?COMBAT_BUFF_ACTION_EFFECTIVE, ?COMBAT_BUFF_CHANGE_HP, AddHp, ?false),
                            combat_dict:push_buff_play(BuffPlay)
                    end;
                false ->
                    %% 这个地方的buffplay 是让客户端的回合数减一
                    BuffPlay = to_buff_play(Pos, CBuff, ?COMBAT_BUFF_ACTION_EFFECTIVE, ?COMBAT_BUFF_CHANGE_HP, 0, ?false),
                    combat_dict:push_buff_play(BuffPlay)
            end
    end;
deal_buff_when_round_begin(_CBuff, _, _) ->
    ok.

%% 范围伤害
do_range_hurt(_Pos, TPos, CBuff = #combat_buff{buff_result = BuffResult, actor = Actor}) ->
    case combat_dict:object(TPos) of 
        #fight_object{hp = Hp} when Hp > 0 ->
            #fight_object{lev = ActorLev} = combat_dict:object(Actor),
            ActorSpeed = combat_effect:speed(Actor),
            Hurt0 = list_util:keyfind(add_hp, BuffResult, 0),
            SpeedPer = list_util:keyfind(add_hp_speed_per, BuffResult, 0),
            SpeedPerLev = list_util:keyfind(add_hp_speed_per_lev_control, BuffResult, 0),
            Hurt = Hurt0 + round(ActorSpeed * SpeedPer / 1000 + ActorSpeed * ActorLev * SpeedPerLev / 1000),
            ?COMBAT_INFO("do_range_hurt TPos:~w speed_per:~w speed:~w Hurt:~w", [TPos, SpeedPer, combat_effect:speed(Actor), Hurt]),
            combat_dict:set_buff_be_hurt({Actor, TPos}),
            combat_statistics:add_hurt(Actor, TPos, Hurt),
            IsDead = combat_effect:add_hp(TPos, Hurt),
            case IsDead of
                true -> combat_dict:push_rand_begin_deads({TPos, Actor});
                _ -> ok
            end,
            combat_dict:push_rand_begin_all_dps({TPos, -Hurt}),
            IsDead2 = util:atom_to_int(IsDead),
            BuffPlay = to_buff_play(TPos, CBuff, ?COMBAT_BUFF_ACTION_LOSE_HP, ?COMBAT_BUFF_CHANGE_HP, Hurt, IsDead2),
            combat_dict:push_buff_play(BuffPlay);
        _ -> skip 
    end.

%% @doc 破咒，是诅咒buff提前生效
-spec effect_curse(integer()) -> [#buff_play{}].

effect_curse(Target) ->
    #fight_object{buff_list = BuffList} = combat_dict:object(Target),
    do_effect_curse(Target, BuffList, [], []).

do_effect_curse(_Target, [], BuffPlays, Deads) -> {lists:reverse(BuffPlays), lists:reverse(Deads)};
do_effect_curse(Target, [CBuff = #combat_buff{buff_result_type = curse, buff_result = BuffResult} | T], BuffPlays, Deads) ->
    Object = #fight_object{buff_list = BuffList} = combat_dict:object(Target),
    case combat_util:is_dead(Object) of
        true -> {lists:reverse(BuffPlays), lists:reverse(Deads)};
        false ->
            case has_invincible_buff(Object) of
                true ->
                    NewObject = Object#fight_object{buff_list = lists:delete(CBuff, BuffList)},
                    combat_dict:save_object(NewObject),
                    BuffPlay = to_buff_play(Target, CBuff, ?COMBAT_BUFF_ACTION_REMOVE),
                    do_effect_curse(Target, T, [BuffPlay | BuffPlays], Deads);
                false ->
                    Hurt0 = list_util:keyfind(add_hurt, BuffResult, 0),

                    %% 护盾,这个函数会改变TO
                    NewObject = Object#fight_object{buff_list = lists:delete(CBuff, BuffList)},
                    {Hurt, ShieldBuffPlays} = combat_buff:reduce_hurt_by_shield(none, NewObject, Hurt0),
                    ?COMBAT_INFO("buff_curse pos=~w hurt= ~w=>~w", [Target, Hurt0, Hurt]),
                    combat_effect:reduce_hurt_play(Target, Hurt0 - Hurt),
                    %% [combat_dict:push_buff_play(BP) || BP <- ShieldBuffPlays],

                    IsDead = combat_effect:add_hp(Target, -Hurt),
                    combat_dict:push_rand_begin_all_dps({Target, Hurt}),
                    IsDead2 = util:atom_to_int(IsDead),
                    NewDeads = util:if_true(IsDead, [Target | Deads], Deads),
                    BuffPlay = to_buff_play(Target, CBuff, ?COMBAT_BUFF_ACTION_REMOVE, ?COMBAT_BUFF_CHANGE_HP, -Hurt, IsDead2),
                    do_effect_curse(Target, T, [BuffPlay | ShieldBuffPlays] ++ BuffPlays, NewDeads)
            end
    end;
do_effect_curse(Target, [_H | T], BuffPlays, Deads) ->
    do_effect_curse(Target, T, BuffPlays, Deads).



%% @doc 回合结束的时候清buff

clean_timeout_buff(Actor) ->
    AO = combat_dict:object(Actor),
    Round = combat_util:combat_round(AO),
    {TimeoutBuffs, RemainBuffs} =
        lists:partition(fun(CBuff) -> is_timeout_buff(CBuff,Round) end, buffs(AO)),
    %% 这个地方没有重新算属性，在回合开始的时候会所有单位都算
    %% 要彻底清掉buff而不是减少一层buff的时候，join_num要为0
    [buff_remove_play(0, Actor, CBuff) || CBuff <- TimeoutBuffs],
    [begin BuffPlay = to_buff_play(Actor, CBuff, ?COMBAT_BUFF_ACTION_EFFECTIVE),
    combat_dict:push_buff_play(BuffPlay)
     end || CBuff <- RemainBuffs],
    AO1 = AO#fight_object{buff_list = RemainBuffs},
    combat_dict:save_object(AO1).

%% buff是否过期
is_timeout_buff(CombatBuff, Round) ->
    CombatBuff#combat_buff.end_round =< Round.

%% 同个id的护盾buff不可以叠加的
reduce_hurt_by_shield_(AO, Pos, Buffs, Hurt) ->
    reduce_hurt_by_shield_1(AO, Pos, Buffs, [], Hurt, []).

reduce_hurt_by_shield_1(_AO, _Pos, [], NewBuffs, Hurt, BuffPlays) -> {NewBuffs, Hurt, BuffPlays};
reduce_hurt_by_shield_1(AO, Pos, [#combat_buff{buff_result = BuffResult} = H | T], NewBuffs, Hurt, BuffPlays) ->
    case lists:keyfind(add_shield, 1, BuffResult) of
        false ->
            reduce_hurt_by_shield_1(AO, Pos, T, [H | NewBuffs], Hurt, BuffPlays);
        {add_shield, Val} when Val > Hurt ->
%%            H1 = H#combat_buff{buff_result = [{add_shield, Val - Hurt}]},
            H1 = H#combat_buff{buff_result = lists:keystore(add_shield, 1, BuffResult, {add_shield, Val - Hurt})},
            {NewBuffs ++ [H1 | T], 0, BuffPlays};
        {add_shield, Val} when Val =:= Hurt ->
            BP = to_buff_play(Pos, H#combat_buff{join_num = 0}, ?COMBAT_BUFF_ACTION_REMOVE),
            BPList = case hurt_when_shield_break(AO, H) of
                         pass -> [BP];
                         BP1 -> [BP1, BP]
                     end,
            {NewBuffs ++ T, 0, BPList ++  BuffPlays};
        {add_shield, Val} ->
            ?COMBAT_INFO("~w 护盾值不足 val=~w hurt=~w => ~w", [Pos, Val, Hurt, Hurt - Val]),
            BP = to_buff_play(Pos, H#combat_buff{join_num = 0}, ?COMBAT_BUFF_ACTION_REMOVE),
            BPList = case hurt_when_shield_break(AO, H) of
                         pass -> [BP];
                         BP1 -> [BP1, BP]
                     end,
            reduce_hurt_by_shield_1(AO, Pos, T, NewBuffs, Hurt - Val, BPList ++ BuffPlays)
    end.

hurt_when_shield_break(AO = #fight_object{pos = Pos}, CombatBuff = #combat_buff{buff_result = BuffResult}) ->
    case list_util:keyfind(add_hurt, BuffResult) of
        undefined -> pass;
        Hurt ->
            IsDead = combat_effect:deduct_hp(AO, Hurt),
            to_buff_play(Pos, CombatBuff, ?COMBAT_BUFF_ACTION_EFFECTIVE, ?COMBAT_BUFF_CHANGE_HP, -Hurt, util:atom_to_int(IsDead))
    end;
hurt_when_shield_break(_, _) ->
    pass.

%% 计算反伤
%% return {[#buff_play{}], IsDead :: true | false}.

do_calc_anti_hurt(TPos, Hurt, Hurt2, Buffs) ->
    do_calc_anti_hurt_(TPos, Hurt, Hurt2, Buffs, []).

do_calc_anti_hurt_(_TPos, _Hurt, _Hurt2, [], BuffPlays) -> {BuffPlays, false};
do_calc_anti_hurt_(TPos, Hurt, Hurt2, [CombatBuff = #combat_buff{probability = Pro, bid = BuffBid, group = Group, actor = Actor, buff_result_type = anti_hurt, buff_result = Result} | T1], BuffPlays) ->
    T =
    case skill_data:get_buff(BuffBid) of
        #combat_buff_data{join_type = use_by_pro} -> [B || B = #combat_buff{group = Group1} <- T1, Group =/= Group1];
        _ -> T1 
    end,
    case rand:uniform(1000) < Pro of
        true ->
            case combat_util:is_dead(TPos) of
                true -> {BuffPlays, true};
                false ->
                    %% 2019.4.15 增加处理，反伤buff播放时把end_round设置为0，处理普罗米修斯反伤盾被攻击时攻击方会出现图标的Bug
                    CombatBuffT = CombatBuff#combat_buff{end_round = 0},
                    Object = combat_dict:object(TPos),
                    case list_util:keyfind(per, Result, 0) of
                        0 ->
                            case list_util:keyfind(add_hp_by_atk, Result, 0) of
                                0 ->
                                    case list_util:keyfind(add_hp_by_actor_max_hp, Result, 0) of
                                        0 -> do_calc_anti_hurt_(TPos, Hurt, Hurt2, T, BuffPlays);
                                        HpPer ->
                                            HpMax = combat_effect:hp_max(Actor),
                                            AntiHurt0 = trunc(HpMax * HpPer / ?BASE_DATA),
                                            {AntiHurt, ReduceBuffPlays} = combat_buff:reduce_hurt_by_shield(none, Object, AntiHurt0),
                                            ?COMBAT_INFO("do_calc_anti_hurt hurt by shield ~w HpChanged ~w=>~w",[BuffPlays, AntiHurt0, AntiHurt]),
                                            combat_effect:reduce_hurt_play(TPos, AntiHurt0 - AntiHurt),
                                            case combat_effect:deduct_hp(TPos, AntiHurt) of
                                                true ->
                                                    BuffPlay = to_buff_play(TPos, CombatBuffT, ?COMBAT_BUFF_ACTION_EFFECTIVE, ?COMBAT_BUFF_CHANGE_HP, -AntiHurt, ?true),
                                                    {[BuffPlay | ReduceBuffPlays], true};
                                                false ->
                                                    BuffPlay = to_buff_play(TPos, CombatBuffT, ?COMBAT_BUFF_ACTION_EFFECTIVE, ?COMBAT_BUFF_CHANGE_HP, -AntiHurt, ?false),
                                                    do_calc_anti_hurt_(TPos, Hurt, Hurt2, T, ReduceBuffPlays ++ [BuffPlay | BuffPlays])
                                            end
                                    end;
                                Atk ->
                                    ActorAtk = combat_effect:attack(Actor),
                                    AntiHurt0 = trunc(ActorAtk * Atk / ?BASE_DATA),
                                    {AntiHurt, ReduceBuffPlays} = combat_buff:reduce_hurt_by_shield(none, Object, AntiHurt0),
                                    ?COMBAT_INFO("do_calc_anti_hurt hurt by shield ~w HpChanged ~w=>~w",[BuffPlays, AntiHurt0, AntiHurt]),
                                    combat_effect:reduce_hurt_play(TPos, AntiHurt0 - AntiHurt),
                                    case combat_effect:deduct_hp(TPos, AntiHurt) of
                                        true ->
                                            BuffPlay = to_buff_play(TPos, CombatBuffT, ?COMBAT_BUFF_ACTION_EFFECTIVE, ?COMBAT_BUFF_CHANGE_HP, -AntiHurt, ?true),
                                            {[BuffPlay | ReduceBuffPlays], true};
                                        false ->
                                            BuffPlay = to_buff_play(TPos, CombatBuffT, ?COMBAT_BUFF_ACTION_EFFECTIVE, ?COMBAT_BUFF_CHANGE_HP, -AntiHurt, ?false),
                                            do_calc_anti_hurt_(TPos, Hurt, Hurt2, T, ReduceBuffPlays ++ [BuffPlay | BuffPlays])
                                    end
                            end;
                        Per ->
                            AntiHurt0 = trunc(Hurt * Per / ?BASE_DATA),
                            {AntiHurt, ReduceBuffPlays} = combat_buff:reduce_hurt_by_shield(none, Object, AntiHurt0),
                            ?COMBAT_INFO("do_calc_anti_hurt hurt by shield ~w HpChanged ~w=>~w",[BuffPlays, AntiHurt0, AntiHurt]),
                            combat_effect:reduce_hurt_play(TPos, AntiHurt0 - AntiHurt),
                            case combat_effect:deduct_hp(TPos, AntiHurt) of
                                true ->
                                    BuffPlay = to_buff_play(TPos, CombatBuffT, ?COMBAT_BUFF_ACTION_EFFECTIVE, ?COMBAT_BUFF_CHANGE_HP, -AntiHurt, ?true),
                                    {[BuffPlay | ReduceBuffPlays], true};
                                false ->
                                    BuffPlay = to_buff_play(TPos, CombatBuffT, ?COMBAT_BUFF_ACTION_EFFECTIVE, ?COMBAT_BUFF_CHANGE_HP, -AntiHurt, ?false),
                                    do_calc_anti_hurt_(TPos, Hurt, Hurt2, T, ReduceBuffPlays ++ [BuffPlay | BuffPlays])
                            end
                    end
            end;
        false ->
            do_calc_anti_hurt_(TPos, Hurt, Hurt2, T, BuffPlays)
    end;
do_calc_anti_hurt_(TPos, Hurt, Hurt2, [CombatBuff = #combat_buff{probability = Pro, bid = BuffBid, group = Group, actor = _Actor, buff_result_type = anti_and_reduction, buff_result = Result} | T1], BuffPlays) ->
    T =
        case skill_data:get_buff(BuffBid) of
            #combat_buff_data{join_type = use_by_pro} -> [B || B = #combat_buff{group = Group1} <- T1, Group =/= Group1];
            _ -> T1
        end,
    case rand:uniform(1000) < Pro of
        true ->
            case combat_util:is_dead(TPos) of
                true -> {BuffPlays, true};
                false ->
                    CombatBuffT = CombatBuff#combat_buff{end_round = 0},
                    Object = combat_dict:object(TPos),
                    case list_util:keyfind(anti_per, Result, 0) of
                        0 ->
                            do_calc_anti_hurt_(TPos, Hurt, Hurt2, T, BuffPlays);
                        Per ->
                            AntiHurt0 = trunc(Hurt2 * Per / ?BASE_DATA),
                            {AntiHurt, ReduceBuffPlays} = combat_buff:reduce_hurt_by_shield(none, Object, AntiHurt0),
                            ?COMBAT_INFO("do_calc_anti_hurt hurt by shield ~w HpChanged ~w=>~w",[BuffPlays, AntiHurt0, AntiHurt]),
                            combat_effect:reduce_hurt_play(TPos, AntiHurt0 - AntiHurt),
                            case combat_effect:deduct_hp(TPos, AntiHurt) of
                                true ->
                                    BuffPlay = to_buff_play(TPos, CombatBuffT, ?COMBAT_BUFF_ACTION_EFFECTIVE, ?COMBAT_BUFF_CHANGE_HP, -AntiHurt, ?true),
                                    {[BuffPlay | ReduceBuffPlays], true};
                                false ->
                                    BuffPlay = to_buff_play(TPos, CombatBuffT, ?COMBAT_BUFF_ACTION_EFFECTIVE, ?COMBAT_BUFF_CHANGE_HP, -AntiHurt, ?false),
                                    do_calc_anti_hurt_(TPos, Hurt, Hurt2, T, ReduceBuffPlays ++ [BuffPlay | BuffPlays])
                            end
                    end
            end;
        false ->
            do_calc_anti_hurt_(TPos, Hurt, Hurt2, T, BuffPlays)
    end;
do_calc_anti_hurt_(TPos, Hurt, Hurt2, [CombatBuff = #combat_buff{probability = Pro, bid = BuffBid, group = Group, actor = _Actor, buff_result_type = anti_hurt_self, buff_result = Result} | T1], BuffPlays) ->
    T =
        case skill_data:get_buff(BuffBid) of
            #combat_buff_data{join_type = use_by_pro} -> [B || B = #combat_buff{group = Group1} <- T1, Group =/= Group1];
            _ -> T1
        end,
    case rand:uniform(1000) < Pro of
        true ->
            case combat_util:is_dead(TPos) of
                true -> {BuffPlays, true};
                false ->
                    CombatBuffT = CombatBuff#combat_buff{end_round = 0},
                    Object = combat_dict:object(TPos),
                    case list_util:keyfind(anti_per, Result, 0) of
                        0 ->
                            do_calc_anti_hurt_(TPos, Hurt, Hurt2, T, BuffPlays);
                        Per ->
                            AntiHurt0 = trunc(Hurt2 * Per / ?BASE_DATA),
                            {AntiHurt, ReduceBuffPlays} = combat_buff:reduce_hurt_by_shield(none, Object, AntiHurt0),
                            ?COMBAT_INFO("do_calc_anti_hurt hurt by shield ~w HpChanged ~w=>~w",[BuffPlays, AntiHurt0, AntiHurt]),
                            combat_effect:reduce_hurt_play(TPos, AntiHurt0 - AntiHurt),
                            case combat_effect:deduct_hp(TPos, AntiHurt) of
                                true ->
                                    BuffPlay = to_buff_play(TPos, CombatBuffT, ?COMBAT_BUFF_ACTION_EFFECTIVE, ?COMBAT_BUFF_CHANGE_HP, -AntiHurt, ?true),
                                    {[BuffPlay | ReduceBuffPlays], true};
                                false ->
                                    BuffPlay = to_buff_play(TPos, CombatBuffT, ?COMBAT_BUFF_ACTION_EFFECTIVE, ?COMBAT_BUFF_CHANGE_HP, -AntiHurt, ?false),
                                    do_calc_anti_hurt_(TPos, Hurt, Hurt2, T, ReduceBuffPlays ++ [BuffPlay | BuffPlays])
                            end
                    end
            end;
        false ->
            do_calc_anti_hurt_(TPos, Hurt, Hurt2, T, BuffPlays)
    end;
do_calc_anti_hurt_(TPos, Hurt, Hurt2, [_H| T], BuffPlays) ->
    do_calc_anti_hurt_(TPos, Hurt, Hurt2, T, BuffPlays).

do_trigger_anti_attack(AO = #fight_object{pos = APos}, TPos) ->
    NormalSkillId = combat_util:normal_skill_id(AO),
    combat_dict:save_use_skill_when_trigger(APos, TPos, NormalSkillId, 0).

%%%%.................... 控制buff.........%%%%%%%%%%%%%%%

%% 眩晕但不是虚弱
has_dizzy_not_weak(#fight_object{buff_list = Buffs0}) ->
    Buffs = [B || B <- Buffs0, not lists:keymember(weak, 1, B#combat_buff.buff_result)],
    has_buff_by_type(dizzy, Buffs).

%% 眩晕
has_dizzy(#fight_object{buff_list = Buffs}) ->
    has_buff_by_type(dizzy, Buffs).

%% 沉默
has_silence(#fight_object{buff_list = Buffs}) ->
    has_buff_by_type(silence, Buffs).

%% 混乱
has_confusion(#fight_object{buff_list = Buffs}) ->
    has_buff_by_type(confusion, Buffs).


%% 嘲讽
has_taunt(#fight_object{buff_list = Buffs}) ->
    BuffList = sort_buffs(Buffs),
    case lists:keyfind(taunt, #combat_buff.buff_result_type, BuffList) of
        false -> false;
        #combat_buff{actor = Actor} -> {true, Actor}
    end.

%% 是否是死亡时也能增加的buff
is_dead_add(BuffBid) ->
    #combat_buff_data{buff_result_type = Type} = skill_data:get_buff(BuffBid),
    Type =:= forbidden_revive orelse Type =:= ghost.

%% 禁止治疗
has_forbidden_add_hp(#fight_object{buff_list = Buffs}) ->
    has_buff_by_type(forbidden_add_hp, Buffs).

%% 禁止复活
has_forbidden_revive(Pos) when is_integer(Pos) ->
    has_forbidden_revive(combat_dict:object(Pos));
has_forbidden_revive(#fight_object{buff_list = Buffs}) ->
    has_buff_by_type(forbidden_revive, Buffs).

%% 无敌, 扣无敌次数
has_invincible(AtkPos, _FO = #fight_object{buff_list = Buffs}) when AtkPos > 30 ->
    case has_buff_by_type(invincible, Buffs) of
        true -> {true, []};
        false -> false
    end;
has_invincible(_AtkPos, FO = #fight_object{buff_list = Buffs}) ->
    %% 判断有没有无敌次数盾
    case check_to_use_count_invincible(FO) of
        false ->
            case has_buff_by_type(invincible, Buffs) of
                true -> {true, []};
                false -> false
            end;
        {true, BuffPlays} -> {true, BuffPlays}
    end.

%% @doc 是否有无敌buff
has_invincible_buff(#fight_object{buff_list = Buffs}) ->
    has_buff_by_type(invincible, Buffs) orelse has_buff_by_type(count_invincible, Buffs).
%% @doc 是否有无敌buff
has_invincible_buff2(#fight_object{buff_list = Buffs}) ->
    has_buff_by_type(invincible, Buffs).

%% @doc 是否有护盾
has_shield(#fight_object{buff_list = Buffs}) ->
    has_buff_by_type(add_shield, Buffs).

%% 保命
has_no_dead(#fight_object{buff_list = Buffs}) ->
    has_buff_by_type(no_dead, Buffs).

%% 忘却,不能使用被动技能，但是可以用装备被动
has_forgotten(#fight_object{buff_list = Buffs}) ->
    has_buff_by_type(forgotten, Buffs).

%% 忘却1,不能暴击，不能使用被动技能，但是可以用装备被动
has_forgotten1(#fight_object{buff_list = Buffs}) ->
    has_buff_by_type(forgotten1, Buffs).

%% 忘却2,不能使用被动技能
has_forgotten2(#fight_object{buff_list = Buffs}) ->
    has_buff_by_type(forgotten2, Buffs).

%% 忘却3,不能暴击
has_forgotten3(#fight_object{buff_list = Buffs}) ->
    has_buff_by_type(forgotten3, Buffs).

%% 致盲，不暴击，伤害减少25%
has_blinding(#fight_object{buff_list = Buffs}) ->
    BuffList = sort_buffs(Buffs),
    case lists:keyfind(blinding, #combat_buff.buff_result_type, BuffList) of
        false -> false;
        #combat_buff{probability = Pro, buff_result = Result} ->
            case rand:uniform(?BASE_DATA) < Pro of
                true ->
                    {true, list_util:keyfind(per, Result, 250)};
                false -> false
            end
    end.

%% 是否有死亡印记
has_death_mark(#fight_object{buff_list = Buffs}) ->
    [CBuff || CBuff = #combat_buff{group = G} <- Buffs, G =:= 292] =/= [].

%% 洞察
has_insight(#fight_object{buff_list = Buffs}) ->
    has_buff_by_type(insight, Buffs).

%% 隐身
has_hidden(#fight_object{buff_list = Buffs}) ->
    has_buff_by_type(hidden, Buffs).

%% 圣光结界
has_enchantment(#fight_object{buff_list = Buffs}) ->
    has_buff_by_type(enchantment, Buffs).

%% 免疫
has_immune(#fight_object{buff_list = Buffs}) ->
    has_buff_by_type(immune, Buffs).

has_sleep(#fight_object{buff_list = Buffs}) ->
    has_buff_by_type(sleep, Buffs).

has_change_distance(#fight_object{buff_list = Buffs}) ->
    BuffList = sort_buffs(Buffs),
    case lists:keyfind(change_distance, #combat_buff.buff_result_type, BuffList) of
        false -> false;
        #combat_buff{buff_result = Result} ->
            {true, list_util:keyfind(per, Result, 0)}
    end.

has_buff_by_type(Type, Buffs) ->
    lists:keymember(Type, #combat_buff.buff_result_type, Buffs).


has_taunt_shield(Pos) when is_integer(Pos) ->
    case combat_dict:object(Pos) of
        #fight_object{buff_list = Buffs} -> has_buff_by_type(taunt_shield, Buffs);
        _ -> false
    end.

%% @doc 判断无敌次数盾

check_to_use_count_invincible(FO = #fight_object{pos = Pos, buff_list = Buffs}) ->
    BuffList = sort_buffs(Buffs),
    case lists:keyfind(count_invincible, #combat_buff.buff_result_type, BuffList) of
        false -> false;
        CBuff = #combat_buff{bid = BuffBid, buff_result = Result, hit_count = HitCount} ->
            Total = list_util:keyfind(hit_count, Result, 0),
            case Total - HitCount of
                1 ->
                    NewBuffs = lists:delete(CBuff, Buffs),
                    combat_dict:save_object(FO#fight_object{buff_list = NewBuffs}),
                    BuffPlay = to_buff_play(Pos, CBuff#combat_buff{join_num = 0}, ?COMBAT_BUFF_ACTION_REMOVE),
                    {true, [BuffPlay]};
                N when N > 0 ->
                    NewCBuff = CBuff#combat_buff{hit_count = HitCount + 1},
                    NewBuffs = lists:keyreplace(BuffBid, #combat_buff.bid, Buffs, NewCBuff),
                    combat_dict:save_object(FO#fight_object{buff_list = NewBuffs}),
                    BuffPlay = to_buff_play(Pos, NewCBuff, ?COMBAT_BUFF_ACTION_EFFECTIVE),
                    {true, [BuffPlay]};
                _ ->
                    false
            end
    end.

invincible_remain_count(#combat_buff{buff_result = Result, hit_count = HitCount}) ->
    Total = list_util:keyfind(hit_count, Result, 0),
    max(0, Total - HitCount).

%% 获取指定结果类型的BUFF
list_buff_result_type(RetType, #fight_object{buff_list = Buffs}) ->
    [Buff || Buff <- Buffs, Buff#combat_buff.buff_result_type =:= RetType].

sort_buffs(Buffs) ->
    lists:reverse(lists:keysort(#combat_buff.group_pro, Buffs)).

act_buffs(Buffs) ->
    Fun = fun(BuffT = #combat_buff{bid = Bid, group = Group}, Acc) ->
            case skill_data:get_buff(Bid) of
                #combat_buff_data{join_type = use_by_pro} ->
                    case lists:keyfind(Group, #combat_buff.group, Acc) of
                        #combat_buff{bid = OldBid} ->
                            Pro = skill_data:get_buff_pro(Bid),
                            Pro2 = skill_data:get_buff_pro(OldBid),
                            case Pro > Pro2 of
                                true ->
                                    lists:keystore(Group, #combat_buff.group, Acc, BuffT);
                                _ ->
                                    Acc
                            end;
                        _ ->
                            [BuffT | Acc]
                    end;
                _ ->
                    [BuffT | Acc]
            end
    end,
    sort_buffs(lists:foldl(Fun, [], Buffs)).

%% 鬼魂复活术
ghost_revive(F = #fight_object{pos = Pos, buff_list = Buffs, hp_max = HpMax, hp = 0}) ->
    case lists:keyfind(ghost, #combat_buff.buff_result_type, Buffs) of 
        CBuff = #combat_buff{buff_result = BuffResult, end_round = EndRound, bid = BuffBid} ->
            BaseRatio = list_util:keyfind(base_ratio, BuffResult, 0), 
            AddRatioList = list_util:keyfind(add_ratio_list, BuffResult, []),
            BuffData = skill_data:get_buff(BuffBid),
            N = combat_util:combat_round(F) - (EndRound - BuffData#combat_buff_data.duration),
            AddRatio = list_util:keyfind(N, AddRatioList, 0),
            Ratio = BaseRatio + AddRatio,
            ?COMBAT_INFO("鬼魂复活术ghost_revive===~w ===> ~w ~w == ~w n = ~w", [Pos, Ratio, AddRatioList, BuffResult, N]),
            case util:rand(1, 1000) < Ratio of 
                true ->
                    Per = list_util:keyfind(per, BuffResult, 0), 
                    HpAdd = max(0, round(HpMax * Per / 1000)),
                    ?COMBAT_INFO("鬼魂复活术ghost_revive===~w ===> ~w ~w == ~w n = ~w hp=~w/~w", [Pos, Ratio, AddRatioList, BuffResult, N, HpAdd, HpMax]),
                    NewF = clear_ghost_buff(F),
                    combat_effect:add_hp(Pos, HpAdd),
                    combat_util:trigger_passive_skill(Pos, when_revive),
                    BuffPlay = to_buff_play(Pos, CBuff#combat_buff{join_num = 0}, ?COMBAT_BUFF_ACTION_REMOVE),
                    BuffPlays = combat_buff:add_buff_when_revive(NewF),
                    combat_effect:save_effect_play(0, 700901, Pos, Pos, 7009001, #{hp_changed => HpAdd, buff_list => [BuffPlay | BuffPlays]});
                _ -> pass 
            end;
        _ -> pass 
    end;
ghost_revive(_) ->
    pass.

%% 清除鬼魂buff
clear_ghost_buff(F = #fight_object{buff_list = Buffs}) ->
    NewBuffs = [B || B = #combat_buff{buff_result_type = BuffResultType, buff_result = BuffResult} <- Buffs, BuffResultType =/= ghost, not lists:keymember(revive_remove, 1, BuffResult)],
    NewF = F#fight_object{buff_list = NewBuffs},
    combat_dict:save_object(NewF),
    NewF.

%% 清除复活效果需移除的buff
clear_remove_buff(F = #fight_object{buff_list = Buffs}, RemoveBuffs) ->
    NewBuffs = [B || B = #combat_buff{bid = Bid} <- Buffs, not lists:member(Bid, RemoveBuffs)],
    NewF = F#fight_object{buff_list = NewBuffs},
    combat_dict:save_object(NewF),
    NewF.

%% 清除复活效果需移除的buff
clear_remove_buff2(F = #fight_object{pos = Pos, buff_list = Buffs}, RemoveBuffs) ->
    Fun = fun(B = #combat_buff{bid = Bid}, {Acc1, Acc2}) ->
        case lists:member(Bid, RemoveBuffs) of
            true ->
                BuffPlayT = to_buff_play(Pos, B#combat_buff{join_num = 0}, ?COMBAT_BUFF_ACTION_REMOVE),
                {Acc1, [BuffPlayT | Acc2]};
            _ ->
                {[B | Acc1], Acc2}
        end
    end,
    {NewBuffs, BuffPlay} = lists:foldl(Fun, {[], []}, Buffs),
%%    NewBuffs = [B || B = #combat_buff{bid = Bid} <- Buffs, not lists:member(Bid, RemoveBuffs)],
    NewF = F#fight_object{buff_list = NewBuffs},
    combat_dict:save_object(NewF),
    {NewF, BuffPlay}.

has_ghost(#fight_object{buff_list = Buffs}) ->
    has_buff_by_type(ghost, Buffs).

%% BUFF移除
buff_remove_play(OrderId, Pos, CBuff = #combat_buff{buff_result = BuffResult}) ->
    BuffPlay = to_buff_play(Pos, CBuff, ?COMBAT_BUFF_ACTION_REMOVE),
    case lists:keyfind(remove_play_eff, 1, BuffResult) of 
        {remove_play_eff, {SkillId, EffBid}} ->
            combat_effect:save_effect_play(OrderId, SkillId, Pos, Pos, EffBid, #{buff_list => [BuffPlay]});
        _ ->
            combat_dict:push_buff_play(BuffPlay) 
    end.

%% 哪吒特殊技能处理，支持多个英雄特殊技能效果叠加
special_skill_add_hurt(#combat_buff{actor = Actor, buff_result = BuffResult}, TPos) ->
    %% 累加每个英雄特殊技能产生的伤害
    lists:sum([
        calculate_single_hero_hurt(Actor, {PartnerBid, SkillGroupId}, TPos)
        || {special_skill_add_hurt, {PartnerBid, SkillGroupId}} <- BuffResult
    ]).

%% 计算单个英雄特殊技能产生的伤害
calculate_single_hero_hurt(Actor, {PartnerBid, SkillGroupId}, TPos) ->
    ActorGroup = combat_util:group(Actor),
    case combat_dict:object(combat_dict:get_group_bid_pos(ActorGroup, PartnerBid)) of 
        FO = #fight_object{pos = Pos, passive_skills = Skills, hp = Hp} when Hp > 0 ->
            case lists:keyfind(SkillGroupId, #skill_data.group, Skills) of
                false ->
                    0;
                #skill_data{effect_list = [EffBid | _]} ->
                    #effect_data{effect_param = EffectParam} = skill_data:get_effect(EffBid),
                    case lists:keyfind(buff_add_hurt, 1, EffectParam) of 
                        {buff_add_hurt, HurtL} ->
                            Hurt = do_special_skill_add_hurt(HurtL, FO, 0),
                            ?COMBAT_INFO("special_skill_add_hurt ~w ==> PartnerBid=~w, SkillGroupId=~w, HurtL=~w, Hurt=~w", [Actor, PartnerBid, SkillGroupId, HurtL, Hurt]),
                            combat_statistics:add_hurt(Pos, TPos, -Hurt),
                            Hurt;
                        _ ->
                            0
                    end
            end;
        _ ->
            0 
    end.

%% 计算特殊技能伤害的辅助函数
do_special_skill_add_hurt([], _FO, Hurt) ->
    round(-Hurt);
do_special_skill_add_hurt([{atk, Atk} | T], FO, Hurt) ->
    NewHurt = Hurt + combat_effect:attack(FO) * Atk / ?BASE_DATA,
    ?COMBAT_INFO("special_skill_add_hurt atk ~w ~w ~w ~w", [Atk, combat_effect:attack(FO), Hurt, NewHurt]),
    do_special_skill_add_hurt(T, FO, NewHurt);
do_special_skill_add_hurt([{hp_max, Per} | T], FO, Hurt) ->
    NewHurt = Hurt + combat_effect:hp_max(FO) * Per / ?BASE_DATA,
    ?COMBAT_INFO("special_skill_add_hurt hp_max ~w ~w ~w ~w", [Per, combat_effect:hp_max(FO), Hurt, NewHurt]),
    do_special_skill_add_hurt(T, FO, NewHurt);
do_special_skill_add_hurt([{hp, Per} | T], FO, Hurt) ->
    NewHurt = Hurt + combat_effect:hp(FO) * Per / ?BASE_DATA,
    ?COMBAT_INFO("special_skill_add_hurt hp ~w ~w ~w ~w", [Per, combat_effect:hp(FO), Hurt, NewHurt]),
    do_special_skill_add_hurt(T, FO, NewHurt).    
%% 获取变身技能
change_look_skill(#fight_object{buff_list = Buffs, active_skills = ActiveSkills}, SkillId) ->
    case lists:keyfind(change_look, #combat_buff.buff_result_type, Buffs) of 
        #combat_buff{buff_result = BuffResult} ->
            case lists:keyfind(skill_order, 1, BuffResult) of 
                {skill_order, {[GroupId | _], SkillMapList}} ->
                    case lists:keymember(SkillId, 2, SkillMapList) of 
                        true ->
                            SkillId;
                        _->
                            case lists:keyfind(SkillId, 1, SkillMapList) of 
                                {SkillId, NewSkillId} ->
                                    NewSkillId;
                                _ ->
                                    case lists:keyfind(GroupId, #skill_data.group, ActiveSkills) of 
                                        #skill_data{bid = NewSkillId} ->
                                            list_util:keyfind(NewSkillId, SkillMapList, SkillId);
                                        _ -> SkillId 
                                    end
                            end 
                    end;
                _ -> SkillId 
            end;
        _ ->
            SkillId 
    end.

%% @doc 使用技能后清除buff
clear_buff_by_use_skill(F, SkillId) ->
    clear_buff_by_use_skill(F, SkillId, true).
clear_buff_by_use_skill(F = #fight_object{pos = Pos, buff_list = Buffs}, SkillId, true) ->
    case skill_lib:is_normal_skill(SkillId) of 
        true -> skip;
        _ ->
            case do_clear_buff_by_use_skill(Buffs, Pos, [], []) of 
                {NewBuffs, BuffPlays = [_ | _]} ->
                    NewF = combat_util:calc_attr(F#fight_object{buff_list = NewBuffs}),
                    combat_dict:save_object(NewF),
                    OrderId = combat_dict:effect_order(),
                    combat_effect:save_effect_play(OrderId, SkillId, Pos, Pos, 0, #{buff_list => BuffPlays});
                _ ->
                    ok 
            end 
    end;
clear_buff_by_use_skill(_F, _SkillId, _) ->
    ok.
do_clear_buff_by_use_skill([], _Pos, Buffs, BuffPlays) ->
    {lists:reverse(Buffs), BuffPlays};
do_clear_buff_by_use_skill([CBuff = #combat_buff{buff_result = BuffResult} | T], Pos, Buffs, BuffPlays) ->
    case lists:keymember(remove_by_use_skill, 1, BuffResult) of 
        true ->
            BuffPlay = to_buff_play(Pos, CBuff, ?COMBAT_BUFF_ACTION_REMOVE),
            do_clear_buff_by_use_skill(T, Pos, Buffs, [BuffPlay | BuffPlays]);
        _ ->
            do_clear_buff_by_use_skill(T, Pos, [CBuff | Buffs], BuffPlays)
    end.

check_add_buff_with_speed(#fight_object{pos = Pos}, #combat_buff{buff_result = BuffResult}) ->
    case lists:keyfind(speed_per, 1, BuffResult) of 
        {_, Val} when is_integer(Val) andalso Val > 0 -> 
            combat_dict:push_get_speed_pos_list(Pos);
        _ ->
            case lists:keyfind(speed, 1, BuffResult) of 
                {_, Val} when is_integer(Val) andalso Val > 0 -> 
                    combat_dict:push_get_speed_pos_list(Pos);
                _ -> false 
            end
    end.
