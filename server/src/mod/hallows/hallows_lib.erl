%%----------------------------------------------------
%% 圣器公共接口
%%
%% @author yzq <741287960@qq.com>
%%----------------------------------------------------
-module(hallows_lib).
-export([
    is_spirit/1
    ,get_all_step/1
    ,get_hallows_attr/3
    ,get_hallows_attr/7
    ,gen_fight_object/2
    ,gen_def_fight_object/3
    ,gen_def_fight_object/8
    ,get_hallows_info/2
    ,get_hallows_info2/2
    ,get_hallows_refine/2
]).
-include("common.hrl").
-include("role.hrl").
-include("item.hrl").
-include("hallows.hrl").
-include("combat.hrl").

%% @doc 判断是否圣灵
-spec is_spirit(#item{}) -> false | true.
is_spirit(#item{type = Type}) ->
    lists:member(Type, ?all_holy_spirit_type).

%% 获取当前总阶数
-spec get_all_step(#role{}) -> pos_integer().
get_all_step(#role{m_hallows = #m_hallows{hallows_list = HallowsList}}) ->
    get_all_step(HallowsList);
get_all_step(NewList) ->
    get_all_step(NewList, 0).
get_all_step([], AllStep) ->
    AllStep;
get_all_step([#hallows{step = Step} | Rest], OldAllStep) ->
    get_all_step(Rest, Step + OldAllStep).

%% 获取圣器加成属性
-spec get_hallows_attr(#role{} | #role_robot{}, pos_integer(), pos_integer()) -> list().
get_hallows_attr(Role = #role{}, Type, HallowsId) ->
    case hallows:get_hallows(Role, HallowsId) of
        #hallows{base_attr = BaseAttr, add_attr = AddAttr} ->
            HallowsAttr = item_lib:merge(BaseAttr, AddAttr),
            Ratio = hallows_data:career_ratio(Type),
            do_calc_ratio(Ratio, HallowsAttr);
        _ ->
            []
    end.

%% 获取圣器加成属性
-spec get_hallows_attr(pos_integer(), pos_integer(), pos_integer(), list(), pos_integer(), pos_integer(), pos_integer()) -> list().
get_hallows_attr(HallowsId, Step, SkillLev, Looks, Lucky, Seal, Type) ->
    case hallows_data:get({HallowsId, Step}) of
        #hallows_data{attr = BaseAttr} ->
            SkillL =  hallows_data:skill_attr(HallowsId),
            AllSkillL = lists:flatten([SkillAttr ||{SkillAttr, SLev}  <- SkillL, SkillLev >= SLev]),
            SealAttr  =  [{AttrId, Val * Seal} || {AttrId, Val} <- hallows_data:get_const(stone_attribute)],
            TempAttr = calc_tmp_attr(HallowsId, Step, Lucky),
            HallowsAttr = item_lib:merge(AllSkillL ++ SealAttr ++ TempAttr, BaseAttr),
            LooksAttr = hallows_look:calc_look_attr(Looks),
            NewHallowsAttr = calc_base_attr_per(LooksAttr, HallowsAttr),
            Ratio = hallows_data:career_ratio(Type),
            do_calc_ratio(Ratio, NewHallowsAttr);
        _ -> []
    end.

%% 按比例获取属性(根据每个职业千分比计算)
do_calc_ratio([], Attr) ->
    Attr;
do_calc_ratio([{Atom, Ratio} | Rest], Acc) ->
    case lists:keyfind(Atom, 1, Acc) of
        false ->
            do_calc_ratio(Rest, Acc);
        {_, Val} ->
            NewVal = util:uround(Val * (Ratio/1000)),
            NewAcc = lists:keystore(Atom, 1, Acc, {Atom, NewVal}),
            do_calc_ratio(Rest, NewAcc)
    end;
do_calc_ratio(_, Acc) ->
    Acc.

calc_tmp_attr(HallowsId, Step, Lucky) ->
    case Step >= ?hallows_max_step orelse Lucky =:= 0 of
        true ->
            [];
        _ ->
            #hallows_data{attr = Attr1, max_lucky = MaxLucky} = hallows_data:get({HallowsId, Step}),
            #hallows_data{attr = Attr2} = hallows_data:get({HallowsId, Step + 1}),
            Attr3 = do_calc_tmp_attr(Attr2, Attr1, []),
            Ratio = hallows_data:get_const(temporary_ratio),
            [{AttrId, util:uround( (Lucky/MaxLucky) * Val * (Ratio/1000))} || {AttrId, Val} <- Attr3]
    end.
do_calc_tmp_attr([], _, Acc) ->
    Acc;
do_calc_tmp_attr([{AttrId, Val}|Rest], Attr, AccAttr) ->
    case lists:keyfind(AttrId, 1, Attr) of
        false ->
            do_calc_tmp_attr(Rest, Attr, AccAttr);
        {_, OldVal} ->
            do_calc_tmp_attr(Rest, Attr, [{AttrId, max(0, Val - OldVal)}|AccAttr])
    end.

%% @doc 获取神器等级/技能等级
get_hallows_info(Role, Id) ->
    case hallows:get_hallows(Role, Id) of
        #hallows{id = Id, step = Step, skill = Skills} ->
            SkillLev = case Skills of
                [#hallows_skill{lev = SLev}|_] -> SLev;
                _ -> 1
            end,
            {Id, Step, SkillLev};
        _ ->
            {0, 0, 0}
    end.

%% @doc 获取神器等级/技能等级
get_hallows_info2(Role, Id) ->
    case hallows:get_hallows(Role, Id) of
        #hallows{id = Id, step = Step, skill = Skills, seal = Seal, lucky = Lucky, look_id = LookId} ->
            SkillLev = case Skills of
                           [#hallows_skill{lev = SLev}|_] -> SLev;
                           _ -> 1
                       end,
            LookIds = hallows_look:get_look_id(Role),
            {Id, Step, SkillLev, LookId, LookIds, Lucky, Seal};
        _ ->
            {0, 0, 0, 0, [], 0, 0}
    end.

%% @doc 获取神器精炼等级
get_hallows_refine(Role, Id) ->
    case hallows:get_hallows(Role, Id) of
        #hallows{refine_lev = Lev} -> Lev;
        _ -> 0
    end.

%% @doc 圣器转换成战斗单位
gen_fight_object(R = #role_robot{m_hallows = #m_hallows{hallows_list = HallowsList}}, Id) when is_integer(Id) andalso Id > 0 ->
    case lists:keyfind(Id, #hallows.id, HallowsList) of
        Hallows = #hallows{} ->
            gen_fight_object(R, Hallows);
        _ ->
            [] 
    end;
gen_fight_object(Role, Id) when is_integer(Id) andalso Id > 0 ->
    case hallows:get_hallows(Role, Id) of
        Hallows = #hallows{} ->
            gen_fight_object(Role, Hallows);
        _ ->
            [] 
    end;
gen_fight_object(Role, #hallows{id = Id, step = Step, skill = Skills, look_id = LookId, lucky = Lucky, seal = Seal, refine_lev = RefineLev}) ->
    Attr = hallows_data:get_attr({Id, Step}),
    #hallows_data{name = Name, skill_order = SkillGroupOrder} = hallows_data:get({Id, Step}),
    NewSkillGroupOrder = [util:if_true(LookId =:= 0, SkillGroupOrder, hallows_data:skill_look_order({Id, LookId}))],
    AllSkills = [util:if_true(LookId =:= 0, SkillId, hallows_data:skill_look_bid({SkillId, LookId})) || #hallows_skill{skill_bid = SkillId} <- Skills],
    {ActiveSkillIds, PassiveSkillIds} = skill_lib:split_skills(AllSkills),
    ActiveSkills = [skill_data:get_skill(SId) || SId <- ActiveSkillIds],
    PassiveSkills = [skill_data:get_skill(SId) || SId <- PassiveSkillIds],
    SkillOrder = lists:filtermap(fun(GroupId) ->
                    case lists:keyfind(GroupId, #skill_data.group, ActiveSkills) of
                        false -> {true, 0};
                        #skill_data{bid = SId} -> {true, SId}
                    end
                    end, NewSkillGroupOrder),
    SkillLev = case Skills of
        [#hallows_skill{lev = SLev}|_] -> SLev;
        _ -> 1
    end,
    LookIds = hallows_look:get_look_id(Role),
    ExtraData = [{?FIGHT_OBJECT_EXTRA_HALLOWS_LUCKY, Lucky}, {?FIGHT_OBJECT_EXTRA_HALLOWS_SEAL, Seal}, {?FIGHT_OBJECT_EXTRA_HALLOWS_REFINE, RefineLev}],
    ?DEBUG("圣器战斗信息 id=~w step=~w ActiveSkillIds=~w PassiveSkillIds=~w", [Id, Step, ActiveSkillIds, PassiveSkillIds]),
    [#fight_object{base_attr = Attr
        ,fight_attr = Attr
        ,hp = Attr#attr.hp_max
        ,hp_max = Attr#attr.hp_max
        ,object_id = Id
        ,object_bid = Id
        ,object_name = Name
        ,lev = Step
        ,star = LookId  %% 通过该字段来存战斗时的幻化ID
        ,object_type = ?FIGHT_TYPE_HALLOWS
        ,active_skills = ActiveSkills
        ,passive_skills = PassiveSkills
        ,skill_order = SkillOrder
        ,initial_hp_max = Attr#attr.hp_max
        ,awaken_type = SkillLev
        ,hallows_looks = LookIds
        ,extra_data = ExtraData
    }];
gen_fight_object(_Role, _) ->
    [].

%% @doc 机器人圣器转换成战斗单位
gen_def_fight_object(Id, Step, SkillLev) when Id > 0->
    Attr = hallows_data:get_attr({Id, Step}),
    #hallows_data{name = Name, skill_order = SkillGroupOrder} = hallows_data:get({Id, Step}),
    {AllSkills, _, _} = hallows_data:get_skill({Id, SkillLev}),
    {ActiveSkillIds, PassiveSkillIds} = skill_lib:split_skills([AllSkills]),
    ActiveSkills = [skill_data:get_skill(SId) || SId <- ActiveSkillIds],
    PassiveSkills = [skill_data:get_skill(SId) || SId <- PassiveSkillIds],
    SkillOrder = lists:filtermap(fun(GroupId) ->
                    case lists:keyfind(GroupId, #skill_data.group, ActiveSkills) of
                        false -> {true, 0};
                        #skill_data{bid = SId} -> {true, SId}
                    end
                    end, SkillGroupOrder),
    ?DEBUG("机器人圣器战斗信息 id=~w step=~w ActiveSkillIds=~w PassiveSkillIds=~w", [Id, Step, ActiveSkillIds, PassiveSkillIds]),
    [#fight_object{base_attr = Attr
        ,fight_attr = Attr
        ,hp = Attr#attr.hp_max
        ,hp_max = Attr#attr.hp_max
        ,object_id = Id
        ,object_bid = Id
        ,object_name = Name
        ,lev = Step
        ,object_type = ?FIGHT_TYPE_HALLOWS
        ,active_skills = ActiveSkills
        ,passive_skills = PassiveSkills
        ,skill_order = SkillOrder
        ,initial_hp_max = Attr#attr.hp_max
        ,awaken_type = SkillLev
    }];
gen_def_fight_object(_, _, _) -> [].

%% @doc 机器人圣器转换成战斗单位
-spec gen_def_fight_object(pos_integer(), pos_integer(), pos_integer(), pos_integer(), list(), pos_integer(), pos_integer(), pos_integer()) -> list().
gen_def_fight_object(Id, Step, SkillLev, LookId, AllLookIds, Lucky, Seal, RefineLev) when Id > 0->
    Attr = hallows_data:get_attr({Id, Step}),
    #hallows_data{name = Name, skill_order = SkillGroupOrder} = hallows_data:get({Id, Step}),
    NewSkillGroupOrder = [util:if_true(LookId =:= 0, SkillGroupOrder, hallows_data:skill_look_order({Id, LookId}))],
    {AllSkillsT, _, _} = hallows_data:get_skill({Id, SkillLev}),
    AllSkills = [util:if_true(LookId =:= 0, AllSkillsT, hallows_data:skill_look_bid({AllSkillsT, LookId}))],
    {ActiveSkillIds, PassiveSkillIds} = skill_lib:split_skills(AllSkills),
    ActiveSkills = [skill_data:get_skill(SId) || SId <- ActiveSkillIds],
    PassiveSkills = [skill_data:get_skill(SId) || SId <- PassiveSkillIds],
    SkillOrder = lists:filtermap(fun(GroupId) ->
        case lists:keyfind(GroupId, #skill_data.group, ActiveSkills) of
            false -> {true, 0};
            #skill_data{bid = SId} -> {true, SId}
        end
                                 end, NewSkillGroupOrder),
    ?DEBUG("机器人圣器战斗信息 id=~w step=~w ActiveSkillIds=~w PassiveSkillIds=~w", [Id, Step, ActiveSkillIds, PassiveSkillIds]),
    ExtraData = [{?FIGHT_OBJECT_EXTRA_HALLOWS_LUCKY, Lucky}, {?FIGHT_OBJECT_EXTRA_HALLOWS_SEAL, Seal}, {?FIGHT_OBJECT_EXTRA_HALLOWS_REFINE, RefineLev}],
    [#fight_object{base_attr = Attr
        ,fight_attr = Attr
        ,hp = Attr#attr.hp_max
        ,hp_max = Attr#attr.hp_max
        ,object_id = Id
        ,object_bid = Id
        ,object_name = Name
        ,lev = Step
        ,star = LookId
        ,object_type = ?FIGHT_TYPE_HALLOWS
        ,active_skills = ActiveSkills
        ,passive_skills = PassiveSkills
        ,skill_order = SkillOrder
        ,initial_hp_max = Attr#attr.hp_max
        ,awaken_type = SkillLev
        ,hallows_looks = AllLookIds
        ,extra_data = ExtraData
    }];
gen_def_fight_object(_, _, _, _, _, _, _, _) -> [].

%% 属性加成比例加成到神器属性上
calc_base_attr_per([], Attr) ->
    Attr;
calc_base_attr_per([{atk_per, Ratio} | Other], Attr) ->
    case lists:keyfind(atk, 1, Attr) of
        {_, Val} ->
            NewVal = util:round(Val + Val * (Ratio / 1000)),
            NewAttr = lists:keystore(atk, 1, Attr, {atk, NewVal}),
            calc_base_attr_per(Other, NewAttr);
        _ ->
            calc_base_attr_per(Other, Attr)
    end;
calc_base_attr_per([{hp_max_per, Ratio} | Other], Attr) ->
    case lists:keyfind(hp_max, 1, Attr) of
        {_, Val} ->
            NewVal = util:round(Val + Val * (Ratio / 1000)),
            NewAttr = lists:keystore(hp_max, 1, Attr, {hp_max, NewVal}),
            calc_base_attr_per(Other, NewAttr);
        _ ->
            calc_base_attr_per(Other, Attr)
    end;
calc_base_attr_per([AddAttr | Other], Attr) ->
    NewAttr = item_lib:merge(AddAttr, Attr),
    calc_base_attr_per(Other, NewAttr).