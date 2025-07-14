%%----------------------------------------------------
%% 精英赛版本转换
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(arena_champion_ver).
-export([
    do_init_champion_pk/1
    ,do_champion_pk_ver/1
]).
-include("common.hrl").
-include("role.hrl").
-include("arena_champion.hrl").

%% champion_pk数据转换
-spec do_init_champion_pk(atom()) -> ok.
do_init_champion_pk(TabName) ->
    Fun = fun(Data, Acc) ->
        case is_record(Data,champion_pk) of
            true ->
                [Data|Acc];
            _ ->
                {ok, NewData} = do_champion_pk_ver(Data),
                [NewData | Acc]
        end
    end,
    List = dets:foldl(Fun, [], TabName),
    ets:insert(TabName, List),
    dets:insert(TabName, List).

%% champion_pk数据转换
-spec do_champion_pk_ver(term()) -> #champion_pk{}.
do_champion_pk_ver({champion_pk, Id, Step, Round, Group, Score, IsGuess, APos, AId, AName, ALev, AGid, AGname, AFace,
    AAvatarId, ASex, APlist, ABet, APower, AMaxPower, ARobotId, AFormationType, AFormationLev, ATime, BPos, BId, BName,
    BLev, BGid, BGname, BFace, BAvatarId, BSex, BPlist, BBet, BPower, BMaxPower, BFormationType, BFormationLev, BRobotId,
    BTime, Ret, ReplayId, DiffPower, PkRlist}) ->
    ASpriteLev = 0,
    ASprites = [],
    BSpriteLev = 0,
    BSprites = [],
    do_champion_pk_ver({champion_pk, Id, Step, Round, Group, Score, IsGuess, APos, AId, AName, ALev, AGid, AGname, AFace,
        AAvatarId, ASex, APlist, ABet, APower, AMaxPower, ARobotId, AFormationType, AFormationLev, ATime, BPos, BId, BName,
        BLev, BGid, BGname, BFace, BAvatarId, BSex, BPlist, BBet, BPower, BMaxPower, BFormationType, BFormationLev, BRobotId,
        BTime, Ret, ReplayId, DiffPower, PkRlist, ASpriteLev, ASprites, BSpriteLev, BSprites});
do_champion_pk_ver({champion_pk, Id, Step, Round, Group, Score, IsGuess, APos, AId, AName, ALev, AGid, AGname, AFace,
        AAvatarId, ASex, APlist, ABet, APower, AMaxPower, ARobotId, AFormationType, AFormationLev, ATime, BPos, BId, BName,
        BLev, BGid, BGname, BFace, BAvatarId, BSex, BPlist, BBet, BPower, BMaxPower, BFormationType, BFormationLev, BRobotId,
        BTime, Ret, ReplayId, DiffPower, PkRlist, ASpriteLev, ASprites, BSpriteLev, BSprites}) ->
    AFaceUpdateTime = 0,
    AFaceFile = <<>>,
    BFaceUpdateTime = 0,
    BFaceFile = <<>>,
    do_champion_pk_ver({champion_pk, Id, Step, Round, Group, Score, IsGuess, APos, AId, AName, ALev, AGid, AGname, AFace,
        AAvatarId, ASex, APlist, ABet, APower, AMaxPower, ARobotId, AFormationType, AFormationLev, ATime, BPos, BId, BName,
        BLev, BGid, BGname, BFace, BAvatarId, BSex, BPlist, BBet, BPower, BMaxPower, BFormationType, BFormationLev, BRobotId,
        BTime, Ret, ReplayId, DiffPower, PkRlist, ASpriteLev, ASprites, BSpriteLev, BSprites, 
        AFaceUpdateTime, AFaceFile, BFaceUpdateTime, BFaceFile
    });
do_champion_pk_ver({champion_pk, Id, Step, Round, Group, Score, IsGuess, APos, AId, AName, ALev, AGid, AGname, AFace,
    AAvatarId, ASex, APlist, ABet, APower, AMaxPower, ARobotId, AFormationType, AFormationLev, ATime, BPos, BId, BName,
    BLev, BGid, BGname, BFace, BAvatarId, BSex, BPlist, BBet, BPower, BMaxPower, BFormationType, BFormationLev, BRobotId,
    BTime, Ret, ReplayId, DiffPower, PkRlist, ASpriteLev, ASprites, BSpriteLev, BSprites, AFaceUpdateTime, AFaceFile, BFaceUpdateTime, BFaceFile}) ->
    AHallowsId = 0,
    BHallowsId = 0,
    do_champion_pk_ver({champion_pk, Id, Step, Round, Group, Score, IsGuess, APos, AId, AName, ALev, AGid, AGname, AFace,
        AAvatarId, ASex, APlist, ABet, APower, AMaxPower, ARobotId, AFormationType, AFormationLev, ATime, BPos, BId, BName,
        BLev, BGid, BGname, BFace, BAvatarId, BSex, BPlist, BBet, BPower, BMaxPower, BFormationType, BFormationLev, BRobotId,
        BTime, Ret, ReplayId, DiffPower, PkRlist, ASpriteLev, ASprites, BSpriteLev, BSprites,
        AFaceUpdateTime, AFaceFile, BFaceUpdateTime, BFaceFile
    });
do_champion_pk_ver(Data = #champion_pk{}) ->
    {ok, Data};
do_champion_pk_ver(_Data) ->
    ?ERR("champion_pk数据转换失败:~w", [_Data]),
    false.
