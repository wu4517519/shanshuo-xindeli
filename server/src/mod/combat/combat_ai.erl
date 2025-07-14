%%%-------------------------------------------------------------------
%%% @author panhao
%%% @copyright (C) 2017, <COMPANY>
%%% @doc
%%%
%%% @end
%%% Created : 16. 一月 2017 16:50
%%%-------------------------------------------------------------------
-module(combat_ai).
-author("Administrator").

%% API
-export([select_skill_by_ai/2]).

-include("combat.hrl").
-include("common.hrl").
-include("partner.hrl").


%% @doc 伙伴和怪物的ai
-spec select_skill_by_ai(#fight_object{}, integer()) -> {false, continue} | {true, TPos::integer(), SkillId::integer()}.
%% select_skill_by_ai(#fight_object{hp = 0}, _) ->
%%     {false, continue};
select_skill_by_ai(Object = #fight_object{pos = Pos}, FocusTarget) ->
    combat_dict:mon_talk(Pos),
    case combat_util:check_action_state(Object, 0, FocusTarget) of    %% 0 表示这个时候还没有选定目标
        {true, RealPos, RealSkillId} ->
            %% 嘲讽, 混乱等状态的时候，目标和技能都有变化
            {true, RealPos, RealSkillId};
        %% {false, continue} ->
        %%     %% 不能出招的时候，直接下回合
        %%     {false, continue};
        _ ->
            case next_skill(Object) of
                0 -> {false, continue};
                {ai, #mon_ai{ai = AiId, talk_target = TalkTarget, talk_content = TalkContent}, TargetPos, SkillId} ->
                    ?COMBAT_INFO("ai skill id ~w,~w bid:~w talk_target:~w, talk_content:~ts",[Pos, SkillId, Object#fight_object.object_bid, TalkTarget, TalkContent]),
                    combat_dict:save_ai_trigger(Pos, AiId),
                    combat_dict:save_talk(Pos, {TalkTarget, TalkContent}),
                    {true, TargetPos, SkillId};
                {Id, TargetPos} ->
                    ?COMBAT_INFO("next skill id ~w,~w",[Pos, Id]),
                    {true, TargetPos, Id}
            end
    end.




%%
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

%% @doc 怪物的技能先走ai，如果没有符合ai的技能，则走正常逻辑

next_skill(Object = #fight_object{object_type = ?FIGHT_TYPE_MON, object_bid = MonBid}) ->
    case unit_data:get_mon_ai(MonBid) of
        AI when AI > 1 ->
            AIList = mon_ai_data:get_ai(AI),
            case check_ai_condition(Object, AIList) of
                false -> next_skill_id(Object, AI);
                {_MonAI, _TPos, 0} -> ?ERR("combat_ai====mon_bid=~w, ai=~w skill=0", [MonBid, AI]), 0;
                {MonAI, TPos, SkillId} -> {ai, MonAI, TPos, SkillId}
            end;
        AI -> next_skill_id(Object, AI)
    end;
next_skill(Object = #fight_object{object_type = ?FIGHT_TYPE_PARTNER, object_bid = PartnerBid}) ->
    case partner_data:get_base(PartnerBid) of
        #partner_base_data{ai = AI} when AI > 1 ->
            AIList = mon_ai_data:get_ai(AI),
            case check_ai_condition(Object, AIList) of
                false -> next_skill_id(Object, AI);
                {_MonAI, _TPos, 0} -> ?ERR("combat_ai====partner_bid=~w, ai=~w skill=0", [PartnerBid, AI]), 0;
                {MonAI, TPos, SkillId} -> {ai, MonAI, TPos, SkillId}
            end;
        #partner_base_data{ai = AI} ->
            next_skill_id(Object, AI)
    end;
next_skill(Object) ->
    next_skill_id(Object, 0).

check_ai_condition(_Object, []) -> false;
check_ai_condition(Object = #fight_object{pos = Pos, active_skills = ActiveSkills}, [#mon_ai{skill_id = SkillGroupId} = H | T]) ->
    case do_check_ai_condition(Object, H) of
        {true, AiTarget} ->
            case group_to_id(SkillGroupId, ActiveSkills) of
                0 -> check_ai_condition(Object, T);
                SkillId ->
                    case skill_cd_limit(Object, SkillId) of
                        true -> check_ai_condition(Object, T);
                        false ->
                            case combat_target:select_skill_target(Pos, SkillId, AiTarget) of
                                0 -> check_ai_condition(Object, T);
                                TPos -> {H, TPos, SkillId}
                            end
                    end
            end;
        false ->
            check_ai_condition(Object, T)
    end.

group_to_id(SkillGroupId, ActiveSkills) ->
    case lists:keyfind(SkillGroupId, #skill_data.group, ActiveSkills) of
        false -> 0;
        #skill_data{bid = SkillId} -> SkillId
    end.

do_check_ai_condition(Object, MonAi = #mon_ai{is_loop = true}) ->
    do_check_ai_condition_(Object, MonAi);
do_check_ai_condition(Object, MonAi = #mon_ai{is_loop = false, ai = AiId}) ->
    case is_trigger_already(Object, AiId) of
        true -> false;
        false ->
            do_check_ai_condition_(Object, MonAi)
    end.

is_trigger_already(#fight_object{pos = Pos}, AiId) ->
    lists:member(AiId, combat_dict:ai_trigger(Pos)).

%% @doc 先判断所有条件满不满足，如果满足，再判断概率

do_check_ai_condition_(Object, #mon_ai{skill_target = IsGenTarget, condition = Condition, rate = Rate}) ->
    case check_condition(Object, Condition, IsGenTarget) of
        {true, AiTarget} ->
            case rand:uniform(1000) =< Rate of
                true -> {true, AiTarget};
                false -> false
            end;
        false -> false
    end.

merge_ai_target(true, Add, Ori) -> lists:usort(Add ++ Ori);
merge_ai_target(false, _Add, Ori) -> Ori.

%% @doc 这个地方加各种条件,列表里面的值是mon_ai_data表里面的条件
check_condition(Object, Condition, IsGenTarget) ->
    check_condition(Object, Condition, IsGenTarget, []).

check_condition(_Object, [], _IsGenTarget, AiTarget) -> {true, AiTarget};
check_condition(Object = #fight_object{pos = Pos}, [{self, hp_per, Compare, Per} | T], IsGenTarget, AiTarget) ->
    %% 根据自身气血判断
    HpPer = combat_effect:hp_per(Object),
    case combat_effect:compare_val(HpPer, Per, Compare) of
        true -> check_condition(Object, T, IsGenTarget, merge_ai_target(IsGenTarget, [Pos], AiTarget));
        false -> false
    end;
check_condition(Object = #fight_object{pos = Pos}, [{Group, ObjectNum, hp_per, Compare, Per} | T], IsGenTarget, AiTarget) ->
    %% 找 满足血量比关系的单位 个数
    HpPerList = [{TPos, trunc(Hp /HpMax * ?BASE_DATA)} ||
        #fight_object{hp = Hp, hp_max = HpMax, pos = TPos} <- group_objects(Pos, Group)],
    PosFit = lists:filtermap(fun({TPos, HpPer}) ->
                case combat_effect:compare_val(HpPer, Per, Compare) of
                    true -> {true, TPos};
                    false -> false
                end
            end, HpPerList),
    ?COMBAT_INFO("check condition ~w,~w,~w, ~w",[Compare, Per, PosFit, HpPerList]),
    case length(PosFit) >= ObjectNum of
        true ->
            check_condition(Object, T, IsGenTarget, merge_ai_target(IsGenTarget, PosFit, AiTarget));
        false -> false
    end;
check_condition(Object, [{target_partner_type, NeedType} | T], IsGenTarget, AiTarget) ->
    %% 判断阵容中有没有指定类型的伙伴
    ObjectAs = [combat_dict:object(Pos) || Pos <- combat_dict:all_a()],
    PartnerBids = [{Pos, partner_lib:partner_type(Bid)} || #fight_object{pos = Pos, object_type = ?FIGHT_TYPE_PARTNER, object_bid = Bid} <- ObjectAs],
    PosFit = [Pos || {Pos, Type} <- PartnerBids, Type =:= NeedType],
    case PosFit of
        [] -> false;
        _ -> check_condition(Object, T, IsGenTarget, merge_ai_target(IsGenTarget, PosFit, AiTarget))
    end;
check_condition(Object = #fight_object{round = Round}, [{round, Compare, N} | T], IsGenTarget, AiTarget) ->
    %% 在第几回合出手

    case combat_effect:compare_val(Round, N, Compare) of
        true -> check_condition(Object, T, IsGenTarget, AiTarget);
        false -> false
    end;
check_condition(Object = #fight_object{active_skills = ActiveSkills, passive_skills = PassiveSkills}, [{has_skill_group, GroupId} | T], IsGenTarget, AiTarget ) ->
    %% 自己是否有这个技能
    case lists:keymember(GroupId, #skill_data.group, ActiveSkills) orelse lists:keymember(GroupId, #skill_data.group, PassiveSkills) of
        true -> check_condition(Object, T, IsGenTarget, AiTarget);
        false -> false
    end;
check_condition(Object = #fight_object{active_skills = ActiveSkills, passive_skills = PassiveSkills}, [{no_skill_group, GroupId} | T], IsGenTarget, AiTarget ) ->
    %% 自己没有有这个技能
    case lists:keymember(GroupId, #skill_data.group, ActiveSkills) orelse lists:keymember(GroupId, #skill_data.group, PassiveSkills) of
        false -> check_condition(Object, T, IsGenTarget, AiTarget);
        true -> false
    end;
check_condition(Object, [{has_buff, BuffGroupId} | T], IsGenTarget, AiTarget ) ->
    %% 自己是否有这个buff
    case combat_buff:has_buff_by_group(Object, BuffGroupId) of
        true -> check_condition(Object, T, IsGenTarget, AiTarget);
        false -> false
    end;
check_condition(Object = #fight_object{pos = Pos}, [{Group, has_buff, BuffGroupId} | T], IsGenTarget, AiTarget) ->
    %% 乙方或者敌方有没有这个buff
    GroupObject = group_objects(Pos, Group),
    PosFit = lists:filtermap(fun(O = #fight_object{pos = TPos}) ->
                        case combat_buff:has_buff_by_group(O, BuffGroupId) of
                            true -> {true, TPos};
                            false -> false
                        end
                    end, GroupObject),
    case PosFit of
        [] -> false;
        _ -> check_condition(Object, T, IsGenTarget, merge_ai_target(IsGenTarget, PosFit, AiTarget))
    end;
check_condition(Object = #fight_object{pos = Pos}, [{Group, has_buff_style, StyleList} | T], IsGenTarget, AiTarget) ->
    %% 乙方或者敌方有没有这个类型的buff
    GroupObject = group_objects(Pos, Group),
    PosFit = lists:filtermap(fun(O = #fight_object{pos = TPos}) ->
        case combat_buff:has_buff_by_style(O, StyleList) of
            true -> {true, TPos};
            false -> false
        end
   end, GroupObject),
    case PosFit of
        [] -> false;
        _ -> check_condition(Object, T, IsGenTarget, merge_ai_target(IsGenTarget, PosFit, AiTarget))
    end;
check_condition(Object, [{not_has_buff, BuffGroupId} | T], IsGenTarget, AiTarget) ->
    case combat_buff:has_buff_by_group(Object, BuffGroupId) of
        false -> check_condition(Object, T, IsGenTarget, AiTarget);
        true -> false
    end;
check_condition(Object = #fight_object{pos = Pos}, [{ally_dead, MonId} | T], IsGenTarget, AiTarget) ->
    AllAlly = [combat_dict:object(Ally) || Ally <- combat_target:all_ally(Pos)],
    case lists:keyfind(MonId, #fight_object.object_bid, AllAlly) of
        #fight_object{hp = Hp} when Hp =< 0 ->
            check_condition(Object, T, IsGenTarget, AiTarget);
        _ -> false
    end;

check_condition(_Object, [H | _T], _IsGenTarget, _AiTarget) ->
    ?ERR("condition todo ~w",[H]),
    false.



group_objects(Pos, enemy) ->
    [combat_dict:object(TPos) || TPos <- combat_target:all_enemy(Pos)];
group_objects(Pos, ally) ->
    [combat_dict:object(TPos) || TPos <- combat_target:all_ally(Pos)].





%% @doc 按顺序出招
-spec next_skill_id(#fight_object{}, Type::non_neg_integer()) -> 0 | {SkillId::integer(), TPos::integer()}.
next_skill_id(Object, 0) ->
    SkillIds = combat_util:next_skill_order_ids(Object),
    next_skill_id_(Object, SkillIds);
next_skill_id(Object, _Type) ->
    SkillIds = combat_util:skill_order_ids(Object),
    next_skill_id_(Object, SkillIds).


next_skill_id_(_Object, []) -> 0;
next_skill_id_(Object, [0| T])  ->
    next_skill_id_(Object, T);
next_skill_id_(Object = #fight_object{pos = Pos}, [H| T])  ->
    case skill_cd_limit(Object, H) of
        true ->
            next_skill_id_(Object, T);
        false ->
            case combat_target:select_skill_target(Pos, H) of
                0 -> next_skill_id_(Object, T);
                TPos -> {H, TPos}
            end
    end.


skill_cd_limit(#fight_object{pos = Pos, round = Round}, SkillId) ->
    combat_util:skill_cd_limit(Pos, SkillId, Round).
