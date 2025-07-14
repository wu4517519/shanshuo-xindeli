%%%-------------------------------------------------------------------
%  冒险版本转换
%% @author yzq<741287960@qq.com>
%%%-------------------------------------------------------------------
-module(adventure_ver).
-export([
         do/1
         ]).

-include("common.hrl").
-include("adventure.hrl").

do({m_adventure, Ver = 1,
    PassId, PassNum, ExplodeNum, Id, Room, FirstRoom, BossRoom, RoomList, BuffList, ProgressReward,
    BuffRefNum, ResetNum, PList, IsKillBoss, PlunderNum, MapMoveDir
    }
) ->
    NewVer = Ver + 1,
    IsBagUsed = 0,
    MAdventure = {m_adventure, NewVer, PassId, PassNum, ExplodeNum, Id, Room, FirstRoom, BossRoom, RoomList, BuffList, ProgressReward,
        BuffRefNum, ResetNum, PList, IsKillBoss, PlunderNum, MapMoveDir, IsBagUsed},
    do(MAdventure);
do({m_adventure, Ver = 2,
    PassId, PassNum, ExplodeNum, Id, Room, FirstRoom, BossRoom, _RoomList, BuffList, ProgressReward,
    BuffRefNum, ResetNum, PList, IsKillBoss, PlunderNum, MapMoveDir, IsBagUsed
    }
) ->
    RoomList = [],
    MapId = 0,
    do({m_adventure, Ver + 1,
        PassId, PassNum, ExplodeNum, Id, Room, FirstRoom, BossRoom, RoomList, BuffList, ProgressReward,
        BuffRefNum, ResetNum, PList, IsKillBoss, PlunderNum, MapMoveDir, IsBagUsed, MapId
       });
do({m_adventure, Ver = 3, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _}) -> 
    PassId = 0,
    PassNum = 0, 
    ExploreNum = 0,
    Id = 0,
    Room = 0,
    FirstRoom = 0,
    BossRoom = 0,
    RoomList = [],
    BuffList = [],
    ShopList = [],
    StartTime = 0, 
    EndTime = 0,
    PList = [],
    IsKillBoss = 0,
    InitTime = 0,
    SkillList = [],
    BagList = [],
    MapId = 0,
    PartnerId = 0,
    do({m_adventure, Ver + 1, PassId, PassNum, ExploreNum, Id, Room, FirstRoom, BossRoom, RoomList, BuffList, ShopList, StartTime, EndTime, PList, IsKillBoss, InitTime, SkillList, BagList, MapId, PartnerId});
do({m_adventure, Ver = 4, PassId, PassNum, ExploreNum, Id, Room, FirstRoom, BossRoom, RoomList, BuffList, ShopList, StartTime, EndTime, PList, IsKillBoss, InitTime, SkillList, BagList, MapId, PartnerId}) ->
    do({m_adventure, Ver + 1, PassId, PassNum, ExploreNum, Id, Room, FirstRoom, BossRoom, RoomList, BuffList, ShopList, StartTime, EndTime, PList, IsKillBoss, InitTime, SkillList, BagList, MapId, PartnerId, []});
do({m_adventure, Ver = 5, PassId, PassNum, ExploreNum, Id, Room, FirstRoom, BossRoom, RoomList, BuffList, ShopList, StartTime, EndTime, PList, IsKillBoss, InitTime, SkillList, BagList, MapId, PartnerId, SkillUsed}) ->
    RoundReward = [],
    RoundEvtGroup = [],
    KillMon = 0,
    do({m_adventure, Ver + 1, PassId, PassNum, ExploreNum, Id, Room, FirstRoom, BossRoom, RoomList, BuffList, ShopList, StartTime, EndTime, PList, IsKillBoss, InitTime, SkillList, BagList, MapId, PartnerId, SkillUsed, RoundReward, RoundEvtGroup, KillMon});
do({m_adventure, Ver = 6, PassId, PassNum, ExploreNum, Id, Room, FirstRoom, BossRoom, RoomList, BuffList, ShopList, StartTime, EndTime, PList, IsKillBoss, InitTime, SkillList, BagList, MapId, PartnerId, SkillUsed, RoundReward, RoundEvtGroup, KillMon}) ->
    MineCombatNum = adventure_mine_data:get_const(free_attack),
    MineRoundCombat = 0,
    MineRoundReward = [],
    CurrentId = Id,
    do({m_adventure, Ver + 1, PassId, PassNum, ExploreNum, Id, Room, FirstRoom, BossRoom, RoomList, BuffList, ShopList, StartTime, EndTime, PList, IsKillBoss, InitTime, SkillList, BagList, MapId, PartnerId, SkillUsed, RoundReward, RoundEvtGroup, KillMon, MineCombatNum, MineRoundCombat, MineRoundReward, CurrentId});
do({m_adventure, Ver = 7, PassId, PassNum, ExploreNum, Id, Room, FirstRoom, BossRoom, RoomList, BuffList, ShopList, StartTime, EndTime, PList, IsKillBoss, InitTime, SkillList, BagList, MapId, PartnerId, SkillUsed, RoundReward, RoundEvtGroup, KillMon, MineCombatNum, MineRoundCombat, MineRoundReward, CurrentId}) ->
    MineBuyCount = 0,
    do({m_adventure, Ver + 1, PassId, PassNum, ExploreNum, Id, Room, FirstRoom, BossRoom, RoomList, BuffList, ShopList, StartTime, EndTime, PList, IsKillBoss, InitTime, SkillList, BagList, MapId, PartnerId, SkillUsed, RoundReward, RoundEvtGroup, KillMon, MineCombatNum, MineRoundCombat, MineRoundReward, CurrentId, MineBuyCount});
do({m_adventure, Ver = 8, PassId, PassNum, ExploreNum, Id, Room, FirstRoom, BossRoom, RoomList, BuffList, ShopList, StartTime, EndTime, PList, IsKillBoss, InitTime, SkillList, BagList, MapId, PartnerId, SkillUsed, RoundReward, RoundEvtGroup, KillMon, MineCombatNum, MineRoundCombat, MineRoundReward, CurrentId, MineBuyCount}) ->
    InitId = 0,
    do({m_adventure, Ver + 1, PassId, PassNum, ExploreNum, Id, Room, FirstRoom, BossRoom, RoomList, BuffList, ShopList, StartTime, EndTime, PList, IsKillBoss, InitTime, SkillList, BagList, MapId, PartnerId, SkillUsed, RoundReward, RoundEvtGroup, KillMon, MineCombatNum, MineRoundCombat, MineRoundReward, CurrentId, MineBuyCount, InitId});
do({m_adventure, Ver = 9, PassId, PassNum, ExploreNum, Id, Room, FirstRoom, BossRoom, RoomList, BuffList, ShopList, StartTime, EndTime, PList, IsKillBoss, InitTime, SkillList, BagList, MapId, PartnerId, SkillUsed, RoundReward, RoundEvtGroup, KillMon, MineCombatNum, MineRoundCombat, MineRoundReward, CurrentId, MineBuyCount, InitId}) ->
    LastNum = 999,
    do({m_adventure, Ver + 1, PassId, PassNum, ExploreNum, Id, Room, FirstRoom, BossRoom, RoomList, BuffList, ShopList, StartTime, EndTime, PList, IsKillBoss, InitTime, SkillList, BagList, MapId, PartnerId, SkillUsed, RoundReward, RoundEvtGroup, KillMon, MineCombatNum, MineRoundCombat, MineRoundReward, CurrentId, MineBuyCount, InitId, LastNum});
do(MAdventure = #m_adventure{ver = ?adventure_ver, plist = PList}) ->
    NewPList = [partner_ver:do_partner_ver(P) || P <- PList],
    {ok, MAdventure#m_adventure{plist = NewPList}};
do(MAdventure) ->
    ?ERR("未知的旧数据:~w", [MAdventure]),
    {ok, MAdventure}.

