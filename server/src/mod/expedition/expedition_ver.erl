%%%-------------------------------------------------------------------
%  远征版本转换
%% @author yzq<741287960@qq.com>
%%%-------------------------------------------------------------------
-module(expedition_ver).
-export([
         do/1
        ,do_expedition_f_pos/1
         ]).

-include("common.hrl").
-include("expedition.hrl").
-include("combat.hrl").

do({m_expedition, Ver = 1, GuardId, PartnerHp, List, Employ, Appoint}
) ->
    NewVer = Ver + 1,
    Difficulty = 0,
    MaxDifficulty = 0,
    LastJoinTime = 0,
    LastDifficulty = {0, 0},
    MaxPower = 0,
    MExpedition = {m_expedition, NewVer, GuardId, PartnerHp, List, Employ, Appoint, Difficulty, MaxDifficulty, LastJoinTime, LastDifficulty, MaxPower},
    do(MExpedition);
do(MExpedition = #m_expedition{ver = ?M_EXPEDITION_VER, list = List, employ = Employ}) ->
    NList = [do_expedition_f_ver(T) || T <- List],
    NEmploy = [do_employ_ver(T) || T <- Employ],
    {ok, MExpedition#m_expedition{list = NList, employ = NEmploy}};
do(MExpedition) ->
    ?ERR("未知的旧数据:~w", [MExpedition]),
    {false, ?T("远征数据转换失败")}.

do_expedition_f_ver(ExpeditionF = #expedition_f{guards = Guards}) ->
    NewGuards = [do_expedition_f_pos(T) || T <- Guards],
    ExpeditionF#expedition_f{guards = NewGuards}.

%% 雇佣版本转换
do_employ_ver({{TarRoleId, Id}, RName, Bid, PLev, Star, BreakLev, Power, IsUsed}) ->
    do_employ_ver({{TarRoleId, Id}, RName, Bid, PLev, Star, BreakLev, Power, IsUsed, []});
do_employ_ver({{TarRoleId, Id}, RName, Bid, PLev, Star, BreakLev, Power, IsUsed, Ext}) -> {{TarRoleId, Id}, RName, Bid, PLev, Star, BreakLev, Power, IsUsed, Ext};
do_employ_ver(FP) ->
    ?ERR("远征敌方伙伴雇佣版本转换失败~w", [FP]),
    FP.

%% 敌方伙伴版本转换
do_expedition_f_pos({expedition_f_pos, Pos, Id, Bid, Lev, Quality, Star, BreakLev, Power, Speed, Atk, Def, Hp, AttrRatio}) ->
    Ext = [{?FIGHT_OBJECT_EXTRA_SKIN, 0}],
    do_expedition_f_pos({expedition_f_pos, Pos, Id, Bid, Lev, Quality, Star, BreakLev, Power, Speed, Atk, Def, Hp, AttrRatio, Ext});
do_expedition_f_pos(FP = #expedition_f_pos{}) -> FP;
do_expedition_f_pos(FP) ->
    ?ERR("远征敌方伙伴数据版本转换失败~w", [FP]),
    FP.
