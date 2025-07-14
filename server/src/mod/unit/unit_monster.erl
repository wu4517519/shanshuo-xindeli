%%%-------------------------------------------------------------------
%%% @author panhao
%%% @copyright (C) 2017, <COMPANY>
%%% @doc
%%%
%%% @end
%%% Created : 13. 一月 2017 10:10
%%%-------------------------------------------------------------------
-module(unit_monster).

%% API
-export([gen_fight_objects/2, gen_fight_objects/4, gen_pos/1, gen_atk_objects/4, get_boss_hp_max/1, to_fight_object/3]).

-include("common.hrl").
-include("combat.hrl").
-include("attr.hrl").
-include("unit.hrl").
-include("formation.hrl").

-spec gen_fight_objects(integer(), integer()) -> [[#fight_object{}]].

gen_fight_objects(Lev, UnitId) ->
    #unit_data{formation = {FormationType, FormationLev}} = unit_data:get(UnitId),
    case unit_data:get_multi_wave(UnitId) of
        [] -> case gen_fight_objects_(Lev, UnitId, FormationType, FormationLev) of
                  false -> [];
                  {true, FOList} -> [FOList]
              end;
        UnitIds ->
            lists:filtermap(fun(Id) -> gen_fight_objects_(Lev, Id, FormationType, FormationLev) end, UnitIds)
    end.

gen_fight_objects(Lev, UnitId, FormationType, FormationLev) ->
    case unit_data:get_multi_wave(UnitId) of
        [] -> case gen_fight_objects_(Lev, UnitId, FormationType, FormationLev) of
                  false -> [];
                  {true, FOList} -> [FOList]
              end;
        UnitIds ->
            lists:filtermap(fun(Id) -> gen_fight_objects_(Lev, Id, FormationType, FormationLev) end, UnitIds)
    end.

gen_fight_objects_(Lev, UnitId, FormationType, FormationLev) ->
    case unit_data:get_monsters(UnitId) of
        undefined ->
            ?ERR("get monsters error ~w", [UnitId]),
            false;
        Monsters ->
            FOList = [to_fight_object(Lev, Pos, MonBid, FormationType, FormationLev) || {Pos, MonBid} <- gen_pos(Monsters)],
            {true, FOList}
    end.

%% @doc 生成攻击阵容的参战者
gen_atk_objects(Lev, PosInfo, FormationType, FormationLev) ->
    [to_fight_object(Lev, Pos, MonBid, FormationType, FormationLev) || {Pos, MonBid} <- PosInfo].

gen_pos(Monsters) ->
    Pos1 = list_util:zip(lists:seq(1, ?MAX_MONSTER_NUM),  Monsters),
    [{Pos, MonBid} ||{Pos, MonBid} <- Pos1, MonBid > 0].

to_fight_object(RoleLev, Pos, MonBid, FormationType, _FormationLev) ->
    #formation_data{pos = FightPosList} = formation_data:get_formation(FormationType),
    FightPos = list_util:keyfind(Pos, FightPosList),
    to_fight_object(RoleLev, FightPos, MonBid).

to_fight_object(RoleLev, FightPos, MonBid) ->
    #unit_data{name = MonName, lev = Lev, career = Career, type = Type, camp_type = CampType} = unit_data:get(MonBid),
    {UnitLev, Attr} = get_attr(RoleLev, MonBid, Lev),
    ActiveSkills = [skill_data:get_skill(Id) || Id <- unit_data:get_active_skills(MonBid)],
    PassiveSkills = [skill_data:get_skill(Id) || Id <- unit_data:get_passive_skills(MonBid)],
    SkillOrder = unit_data:get_skill_order(MonBid),
    #fight_object{base_attr = Attr
        ,fight_attr = Attr
        ,hp = Attr#attr.hp_max
        ,hp_max = Attr#attr.hp_max
        ,object_bid = MonBid
        ,pos = FightPos
        ,object_name = MonName
        ,lev = UnitLev
        ,career = Career
        ,object_type = ?FIGHT_TYPE_MON
        ,active_skills = ActiveSkills
        ,passive_skills = PassiveSkills
        ,skill_order = SkillOrder
        ,is_boss = Type =:= ?unit_mon_boss
        ,initial_hp_max = Attr#attr.hp_max
        ,camp_type = CampType
    }.

get_attr(RLev, MonBid, ULev) ->
    case unit_data:get_attr_mode(MonBid) of
        0 -> {ULev, unit_data:get_attr(MonBid)};
        {lev, ModeId, DiffLev} ->
            {RLev + DiffLev, unit_data:get_attr_by_lev(ModeId, RLev)};
        ModeId ->
            {ULev, unit_data:get_attr_by_lev(ModeId, RLev)}
    end.

%% @doc 获取BOSS最高血量
-spec get_boss_hp_max(pos_integer()) -> pos_integer().
get_boss_hp_max(UnitId) ->
    Monsters = unit_data:get_monsters(UnitId),
    [BossId | _T] = [MonId || MonId <- Monsters, MonId > 0, (unit_data:get(MonId))#unit_data.type =:= ?unit_mon_boss],
    #attr{hp_max = HpMax} = unit_data:get_attr(BossId),
    HpMax.
