%%----------------------------------------------------
%% 巅峰冠军赛版本转换
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(arena_peak_champion_ver).
-export([
    do_init_peak_champion_pk/1
    ,do_init_peak_champion_role/1
    ,do_peak_champion_pk_ver/1
]).
-include("common.hrl").
-include("role.hrl").
-include("arena_peak_champion.hrl").

%% champion_pk数据转换
-spec do_init_peak_champion_pk(atom()) -> ok.
do_init_peak_champion_pk(TabName) ->
    Fun = fun(Data, Acc) ->
        case is_record(Data, peak_champion_pk) of
            true ->
                [Data|Acc];
            _ ->
                {ok, NewData} = do_peak_champion_pk_ver(Data),
                [NewData | Acc]
        end
          end,
    List = dets:foldl(Fun, [], TabName),
    ets:insert(TabName, List),
    dets:insert(TabName, List).

%% arena_peak_champion_role数据转换
-spec do_init_peak_champion_role(atom()) -> ok.
do_init_peak_champion_role(TabName) ->
    Fun = fun(Data, Acc) ->
        case is_record(Data, arena_peak_champion_role) of
            true ->
                [Data|Acc];
            _ ->
                {ok, NewData} = do_peak_champion_role_ver(Data),
                [NewData | Acc]
        end
          end,
    List = dets:foldl(Fun, [], TabName),
    ets:insert(TabName, List),
    dets:insert(TabName, List).

%% arena_peak_champion_role数据转换
-spec do_peak_champion_role_ver(term()) -> #peak_champion_pk{}.
do_peak_champion_role_ver({arena_peak_champion_role, Id, Name, Lev, FaceId, AvatarId, Sex, Power, Defense,
    SpriteLev, Sprites, SpriteAttr, OldRank, OldScore, Score, Score32, Rank, RobotId, Group, Group256, Group64, CombatNum, Win, Lose}) ->
    FaceUpdateTime = 0,
    FaceFile = <<>>,
    do_peak_champion_role_ver({arena_peak_champion_role, Id, Name, Lev, FaceId, AvatarId, Sex, Power, Defense,
        SpriteLev, Sprites, SpriteAttr, OldRank, OldScore, Score, Score32, Rank, RobotId, Group, Group256, Group64, CombatNum, Win, Lose, FaceUpdateTime, FaceFile});
do_peak_champion_role_ver({arena_peak_champion_role, Id, Name, Lev, FaceId, AvatarId, Sex, Power, Defense,
    SpriteLev, Sprites, SpriteAttr, OldRank, OldScore, Score, Score32, Rank, RobotId, Group, Group256, Group64, CombatNum, Win, Lose, FaceUpdateTime, FaceFile}) ->
    SpritesList = [],
    do_peak_champion_role_ver({arena_peak_champion_role, Id, Name, Lev, FaceId, AvatarId, Sex, Power, Defense,
        SpriteLev, Sprites, SpriteAttr, OldRank, OldScore, Score, Score32, Rank, RobotId, Group, Group256, Group64, CombatNum, Win, Lose, FaceUpdateTime, FaceFile, SpritesList});
do_peak_champion_role_ver({arena_peak_champion_role, Id, Name, Lev, FaceId, AvatarId, Sex, Power, Defense,
    SpriteLev, Sprites, SpriteAttr, OldRank, OldScore, Score, Score32, Rank, RobotId, Group, Group256, Group64, CombatNum, Win, Lose, FaceUpdateTime, FaceFile, SpritesList}) ->
    BreakGroups = [],
    do_peak_champion_role_ver({arena_peak_champion_role, Id, Name, Lev, FaceId, AvatarId, Sex, Power, Defense,
        SpriteLev, Sprites, SpriteAttr, OldRank, OldScore, Score, Score32, Rank, RobotId, Group, Group256, Group64, CombatNum, Win, Lose, FaceUpdateTime, FaceFile, SpritesList, BreakGroups});
do_peak_champion_role_ver(Data = #arena_peak_champion_role{}) ->
    {ok, Data};
do_peak_champion_role_ver(_Data) ->
    ?ERR("champion_pk数据转换失败:~w", [_Data]),
    false.

%% champion_pk数据转换
-spec do_peak_champion_pk_ver(term()) -> #peak_champion_pk{}.
do_peak_champion_pk_ver({peak_champion_pk, Id, Step, Round, Group, Score, IsGuess, APos, AId, AName, ALev, AFace,
    AAvatarId, ASex, ADefense, ABet, APower, ARobotId, BPos, BId, BName,
    BLev, BFace, BAvatarId, BSex, BDefense, BBet, BPower, BRobotId, Ret, ResultInfo, DiffPower, PkRlist,
    ASpriteLev, ASprites, ASpriteAttr, BSpriteLev, BSprites, BSpriteAttr}) ->
    AFaceUpdateTime = 0,
    AFaceFile = <<>>,
    BFaceUpdateTime = 0,
    BFaceFile = <<>>,
    do_peak_champion_pk_ver({peak_champion_pk, Id, Step, Round, Group, Score, IsGuess, APos, AId, AName, ALev, AFace,
        AAvatarId, ASex, ADefense, ABet, APower, ARobotId, BPos, BId, BName,
        BLev, BFace, BAvatarId, BSex, BDefense, BBet, BPower, BRobotId, Ret, ResultInfo, DiffPower, PkRlist,
        ASpriteLev, ASprites, ASpriteAttr, BSpriteLev, BSprites, BSpriteAttr,
        AFaceUpdateTime, AFaceFile, BFaceUpdateTime, BFaceFile});
do_peak_champion_pk_ver({peak_champion_pk, Id, Step, Round, Group, Score, IsGuess, APos, AId, AName, ALev, AFace,
    AAvatarId, ASex, ADefense, ABet, APower, ARobotId, BPos, BId, BName,
    BLev, BFace, BAvatarId, BSex, BDefense, BBet, BPower, BRobotId, Ret, ResultInfo, DiffPower, PkRlist,
    ASpriteLev, ASprites, ASpriteAttr, BSpriteLev, BSprites, BSpriteAttr,
    AFaceUpdateTime, AFaceFile, BFaceUpdateTime, BFaceFile}) ->
    ASpritesList = [],
    BSpritesList = [],
    do_peak_champion_pk_ver({peak_champion_pk, Id, Step, Round, Group, Score, IsGuess, APos, AId, AName, ALev, AFace,
        AAvatarId, ASex, ADefense, ABet, APower, ARobotId, BPos, BId, BName,
        BLev, BFace, BAvatarId, BSex, BDefense, BBet, BPower, BRobotId, Ret, ResultInfo, DiffPower, PkRlist,
        ASpriteLev, ASprites, ASpriteAttr, BSpriteLev, BSprites, BSpriteAttr,
        AFaceUpdateTime, AFaceFile, BFaceUpdateTime, BFaceFile, ASpritesList, BSpritesList});
do_peak_champion_pk_ver({peak_champion_pk, Id, Step, Round, Group, Score, IsGuess, APos, AId, AName, ALev, AFace,
    AAvatarId, ASex, ADefense, ABet, APower, ARobotId, BPos, BId, BName,
    BLev, BFace, BAvatarId, BSex, BDefense, BBet, BPower, BRobotId, Ret, ResultInfo, DiffPower, PkRlist,
    ASpriteLev, ASprites, ASpriteAttr, BSpriteLev, BSprites, BSpriteAttr,
    AFaceUpdateTime, AFaceFile, BFaceUpdateTime, BFaceFile, ASpritesList, BSpritesList}) ->
    ABreakGroups = [],
    BBreakGroups = [],
    do_peak_champion_pk_ver({peak_champion_pk, Id, Step, Round, Group, Score, IsGuess, APos, AId, AName, ALev, AFace,
        AAvatarId, ASex, ADefense, ABet, APower, ARobotId, BPos, BId, BName,
        BLev, BFace, BAvatarId, BSex, BDefense, BBet, BPower, BRobotId, Ret, ResultInfo, DiffPower, PkRlist,
        ASpriteLev, ASprites, ASpriteAttr, BSpriteLev, BSprites, BSpriteAttr,
        AFaceUpdateTime, AFaceFile, BFaceUpdateTime, BFaceFile, ASpritesList, BSpritesList, ABreakGroups, BBreakGroups});
do_peak_champion_pk_ver(Data = #peak_champion_pk{}) ->
    {ok, Data};
do_peak_champion_pk_ver(_Data) ->
    ?ERR("champion_pk数据转换失败:~w", [_Data]),
    false.