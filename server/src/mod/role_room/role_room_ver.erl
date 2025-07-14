%%----------------------------------------------------
%% 个人空间版本转换
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(role_room_ver).
-export([
    do/1
    ,do_room_rank_info/1
]).
-include("common.hrl").
-include("role.hrl").
-include("role_room.hrl").

do({m_room, Ver = 1, CityId, FanseList}) ->
    HonorBadges = [],
    HonorPoint = 0,
    UseBadges = [],
    NMRoom = {m_room, Ver + 1, CityId, FanseList, HonorBadges, HonorPoint, UseBadges},
    do(NMRoom);
do({m_room, Ver = 2, CityId, FanseList, HonorBadges, HonorPoint, UseBadges}) ->
    RoomBbsSet = 1,
    RoomBbsNum = 0,
    NMRoom = {m_room, Ver + 1, CityId, FanseList, HonorBadges, HonorPoint, UseBadges, RoomBbsSet, RoomBbsNum},
    do(NMRoom);
do(Room = #m_room{ver = ?ROLE_ROOM_VER}) ->
    {ok, Room};
do(Room) ->
    ?ERR("未知的旧数据:~w", [Room]),
    {ok, Room}.


do_room_rank_info({room_rank_info, Id, Name, Lev, Face, AvatarBid, Time, FansNum, Rank}) ->
    LookId = 0,
    do_room_rank_info({room_rank_info, Id, Name, Lev, Face, AvatarBid, Time, FansNum, Rank, LookId});
do_room_rank_info({room_rank_info, Id, Name, Lev, Face, AvatarBid, Time, FansNum, Rank, LookId}) ->
    FaceUpdateTime = 0,
    FaceFile = <<>>,
    do_room_rank_info({room_rank_info, Id, Name, Lev, Face, AvatarBid, Time, FansNum, Rank, LookId, FaceUpdateTime, FaceFile});
do_room_rank_info(RoomRank = #room_rank_info{}) ->
    {ok, RoomRank}.