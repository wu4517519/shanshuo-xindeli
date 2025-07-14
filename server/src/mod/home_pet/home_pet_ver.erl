%%----------------------------------------------------
%% 萌宠版本转换
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(home_pet_ver).
-export([
    do/1
]).
-include("common.hrl").
-include("role.hrl").
-include("home_pet.hrl").

do({m_home_pet, Ver = 1, Name, Id, ReNameCount, State, CalcTime, StartTime, EndTime, Vigor, VigorTime, SetItem, NextEvtId,
    City, EvtList, DoEvts, AccEvts, FireTime, AccOutTime, AccOutCount}) ->
    AccItems = [],
    do({m_home_pet, Ver + 1, Name, Id, ReNameCount, State, CalcTime, StartTime, EndTime, Vigor, VigorTime, SetItem, NextEvtId,
        City, EvtList, DoEvts, AccEvts, FireTime, AccOutTime, AccOutCount, AccItems});
do({m_home_pet, Ver = 1, Name, Id, ReNameCount, State, CalcTime, StartTime, EndTime, Vigor, VigorTime, SetItem, NextEvtId,
    City, EvtList, DoEvts, AccEvts, FireTime, AccOutTime, AccOutCount, AccItems}) ->
    do({m_home_pet, Ver + 1, Name, Id, ReNameCount, State, CalcTime, StartTime, EndTime, Vigor, VigorTime, SetItem, NextEvtId,
        City, EvtList, DoEvts, AccEvts, FireTime, AccOutTime, AccOutCount, AccItems});
do({m_home_pet, Ver = 2, Name, Id, ReNameCount, State, CalcTime, StartTime, EndTime, Vigor, VigorTime, SetItem, NextEvtId,
    City, EvtList, DoEvts, AccEvts, FireTime, AccOutTime, AccOutCount, AccItems}) ->
    Photos = [],
    Diarys = [],
    DayTalk = 0,
    DayFeed = 0,
    do({m_home_pet, Ver + 1, Name, Id, ReNameCount, State, CalcTime, StartTime, EndTime, Vigor, VigorTime, SetItem, NextEvtId,
        City, EvtList, DoEvts, AccEvts, FireTime, AccOutTime, AccOutCount, AccItems, Photos, Diarys, DayTalk, DayFeed});
do({m_home_pet, Ver = 3, Name, Id, ReNameCount, State, CalcTime, StartTime, EndTime, Vigor, VigorTime, SetItem, NextEvtId,
    City, EvtList, DoEvts, AccEvts, FireTime, AccOutTime, AccOutCount, AccItems, Photos, Diarys, DayTalk, DayFeed}) ->
    PhotosNextId = 0,
    DiarysNextId = 0,
    do({m_home_pet, Ver + 1, Name, Id, ReNameCount, State, CalcTime, StartTime, EndTime, Vigor, VigorTime, SetItem, NextEvtId,
        City, EvtList, DoEvts, AccEvts, FireTime, AccOutTime, AccOutCount, AccItems, Photos, Diarys, DayTalk, DayFeed, PhotosNextId,
        DiarysNextId});
do({m_home_pet, Ver = 4, Name, Id, ReNameCount, State, CalcTime, StartTime, EndTime, Vigor, VigorTime, SetItem, NextEvtId,
    City, EvtList, DoEvts, AccEvts, FireTime, AccOutTime, AccOutCount, AccItems, Photos, Diarys, DayTalk, DayFeed, PhotosNextId,
    DiarysNextId}) ->
    PhotosHad = lists:usort([BId ||{_, BId}<- Photos]),
    do({m_home_pet, Ver + 1, Name, Id, ReNameCount, State, CalcTime, StartTime, EndTime, Vigor, VigorTime, SetItem, NextEvtId,
        City, EvtList, DoEvts, AccEvts, FireTime, AccOutTime, AccOutCount, AccItems, Photos, Diarys, DayTalk, DayFeed, PhotosNextId,
        DiarysNextId, PhotosHad});
do({m_home_pet, Ver = 5, Name, Id, ReNameCount, State, CalcTime, StartTime, EndTime, Vigor, VigorTime, SetItem, NextEvtId,
    City, EvtList, DoEvts, AccEvts, FireTime, _AccOutTime, AccOutCount, AccItems, Photos, Diarys, DayTalk, DayFeed, PhotosNextId,
    DiarysNextId, PhotosHad}) ->
    do({m_home_pet, Ver + 1, Name, Id, ReNameCount, State, CalcTime, StartTime, EndTime, Vigor, VigorTime, SetItem, NextEvtId,
        City, EvtList, DoEvts, AccEvts, FireTime, 0, AccOutCount, AccItems, Photos, Diarys, DayTalk, DayFeed, PhotosNextId,
        DiarysNextId, PhotosHad});
do(Room = #m_home_pet{ver = ?M_HOME_PET_VER, photos_had = PhotosHad}) ->
    {ok, Room#m_home_pet{photos_had = lists:usort(PhotosHad)}};
do(Room) ->
    ?ERR("未知的旧数据:~w", [Room]),
    {ok, Room}.
