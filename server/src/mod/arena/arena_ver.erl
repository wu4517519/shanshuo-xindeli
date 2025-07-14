%%----------------------------------------------------
%% @doc 竞技场版本转换处理
%% 
%% @author whing2012
%% @end
%%----------------------------------------------------
-module(arena_ver).
-export([do/1]).
-include("common.hrl").
-include("arena.hrl").

do(MArena = #m_arena{ref_list = RefList}) ->
    NewRefList = [do_arena_f_ver(I) || I <- RefList],
    {ok, MArena#m_arena{ref_list = NewRefList}}.

do_arena_f_ver({arena_f, Id, Name, Idx, Lev, Sex, Face, Power, Status, FormationType, FormationLev, PosInof, RobotId, AvatarId}) ->
    FaceUpdateTime = 0,
    FaceFile = <<>>,
    do_arena_f_ver({arena_f, Id, Name, Idx, Lev, Sex, Face, Power, Status, FormationType, FormationLev, PosInof, RobotId, AvatarId, FaceUpdateTime, FaceFile});
do_arena_f_ver({arena_f, Id, Name, Idx, Lev, Sex, Face, Power, Status, FormationType, FormationLev, PosInof, RobotId, AvatarId, FaceUpdateTime, FaceFile}) ->
    Gid = {0, <<>>},
    GName = <<>>,
    do_arena_f_ver({arena_f, Id, Name, Idx, Lev, Sex, Face, Power, Status, FormationType, FormationLev, PosInof, RobotId, AvatarId, FaceUpdateTime, FaceFile, Gid, GName});
do_arena_f_ver(ArenaF = #arena_f{}) ->
    ArenaF.
