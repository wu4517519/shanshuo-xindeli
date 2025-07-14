%%%-------------------------------------------------------------------
%  副本版本转换
%% @author yzq<741287960@qq.com>
%%%-------------------------------------------------------------------
-module(sky_ladder_ver).
-export([
         do/1
         ]).

-include("common.hrl").
-include("sky_ladder.hrl").

do({m_sky_ladder, Ver = 1, RefTime, CombatTime, RefList, BestRank, _CanCombatNum,
    HadCombatNum, BuyCombatNum, AccCombatNum, FirstReward, NextResetNine, Worship, WorshipList}
) ->
    NewVer = Ver + 1,
    MSkyLadder = {m_sky_ladder, NewVer, RefTime, CombatTime, RefList, BestRank, sky_ladder_data:get_const(join_times),
        HadCombatNum, BuyCombatNum, AccCombatNum, FirstReward, NextResetNine, Worship, WorshipList, 0, 0, 0},
    do(MSkyLadder);
do(MSkyLadder = #m_sky_ladder{ver = ?m_sky_ladder_ver, ref_list = RefList}) ->
    NewRefList = [sky_ladder_f_ver(I) || I <- RefList],
    {ok, MSkyLadder#m_sky_ladder{ref_list = NewRefList}};
do(MSkyLadder) ->
    ?ERR("未知的旧数据:~w", [MSkyLadder]),
    {false, ?T("天梯数据转换失败")}.

sky_ladder_f_ver({sky_ladder_f, Id, Name, GName, Idx, Lev, VipLev, Sex, Face, Power, Rank, FormationType, FormationLev, HallowsId, PosInfo, RobotId, AvatarId, Look}) ->
    FaceUpdateTime = 0,
    FaceFile = <<>>,
    sky_ladder_f_ver({sky_ladder_f, Id, Name, GName, Idx, Lev, VipLev, Sex, Face, Power, Rank, FormationType, FormationLev, HallowsId, PosInfo, RobotId, AvatarId, Look, FaceUpdateTime, FaceFile});
sky_ladder_f_ver(F = #sky_ladder_f{}) ->
    F.

