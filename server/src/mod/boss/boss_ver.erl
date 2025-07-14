%%%-------------------------------------------------------------------
%  BOSS版本转换
%% @author yzq<741287960@qq.com>
%%%-------------------------------------------------------------------
-module(boss_ver).
-export([
         do/1
         ]).

-include("common.hrl").
-include("boss.hrl").

do({m_boss, Ver = 1,
    BossList, WorldNumTime, WorldCanNum, WorldHadNum, WorldBuyNum, WorldRemind}
) ->
    NewVer = Ver + 1,
    ExtraBoss = [],
    MBoss = {m_boss, NewVer,
        BossList, WorldNumTime, WorldCanNum, WorldHadNum, WorldBuyNum, WorldRemind,
        ExtraBoss
    },
    do(MBoss);
do(MBoss = #m_boss{ver = ?M_BOSS_VER}) ->
    {ok, MBoss};
do(MBoss) ->
    ?ERR("未知的旧数据:~w", [MBoss]),
    {ok, MBoss}.
