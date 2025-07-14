%%----------------------------------------------------
%% 录像文件处理
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(replay_hall_file).
-export([
    load_file_data/1
    ,load_combat_replay/1
    ,load_replay_info/1
    ,save_replay_info/1
    ,save_combat_replay/2
    ,del_replay_info/1
    ,del_combat_replay/1
    ,combat_replay_path/2
    ,replay_info_path/2
]).
-include("common.hrl").
-include("replay_hall.hrl").
-include("combat_replay.hrl").
-define(replay_dir, "./combat_replay").

%% @doc 加载指定录像数据
-spec load_combat_replay(pos_integer()) -> {error, any()} | {ok, pos_integer(), binary()}.
load_combat_replay(ReplayId) ->
    File = combat_replay_path(ReplayId, false),
    case load_file_data(File) of 
        {ok, <<CombatType:32, PlayBin/binary>>} ->
            ?DEBUG("加载录像成功:~w", [ReplayId]),
            {ok, CombatType, PlayBin};
        Err ->
            Err 
    end.

%% @doc 加载录像信息数据
-spec load_replay_info(pos_integer() | {pos_integer(), binary()}) -> {error, any()} | {ok, #replay_info{}}.
load_replay_info(ReplayId) ->
    File = replay_info_path(ReplayId, false),
    case load_file_data(File) of 
        {error, Reason} ->
            {error, Reason};
        {ok, Bin} ->
            NewBin = zlib:uncompress(Bin),
            case util:string_to_term(NewBin) of 
                {ok, Info = #replay_info{}} ->
                    ?DEBUG("加载录像信息成功:~w", [ReplayId]),
                    {ok, Info};
                {error, Err} ->
                    {error, Err};
                _Err ->
                    {error, _Err} 
            end 
    end.

%% @doc 加载一个文件数据
-spec load_file_data(string()) -> {error, any()} | {ok, binary()}.
load_file_data(File) ->
    case file:read_file(File) of
        {error, Reason} -> 
            {error, Reason};
        {ok, Bin} ->
            {ok, Bin}
    end.

%% @doc 保存录像信息数据
-spec save_replay_info(#replay_info{}) -> true | false.
save_replay_info(ReplayInfo = #replay_info{id = ReplayId}) ->
    File = replay_info_path(ReplayId, true),
    case filelib:is_file(File) of
        true ->
            ?ERR("录像信息文件已存在:~s", [File]),
            false;
        _ ->
            Bin = util:term_to_binary(ReplayInfo),
            NewBin = zlib:compress(Bin),
            case file:write_file(File, NewBin) of
                ok -> 
                    ?DEBUG("保存录像信息成功:~w", [ReplayId]),
                    true;
                _Err -> 
                    ?ERR("录像信息文件写入失败:~w err:~w ",[ReplayId, _Err]),
                    false
            end 
    end.

%% @doc 保存录像数据
-spec save_combat_replay(pos_integer(), #combat_replay{}) -> true | false.
save_combat_replay(ReplayId, #combat_replay{combat_plays = PlayBin, combat_type = CombatType}) ->
    File = combat_replay_path(ReplayId, true),
    case filelib:is_file(File) of
        true ->
            ?ERR("录像数据文件已存在:~s", [File]),
            false;
        _ ->
            Bin = <<CombatType:32, PlayBin/binary>>,
            case file:write_file(File, Bin) of
                ok -> 
                    ?DEBUG("保存录像成功:~w", [ReplayId]),
                    true;
                _Err -> 
                    ?ERR("录像数据写入失败:~w err:~w ",[ReplayId, _Err]),
                    false
            end 
    end.

%% @doc 删除录像信息文件 
-spec del_replay_info(pos_integer() | tuple()) -> ok | {error, any()}.
del_replay_info(ReplayId) ->
    File = replay_info_path(ReplayId, false),
    file:delete(File).

%% @doc 删除录像文件 
-spec del_combat_replay(pos_integer()) -> ok | {error, any()}.
del_combat_replay(ReplayId) ->
    File = combat_replay_path(ReplayId, false),
    file:delete(File).

%% @doc 录像信息路径
-spec replay_info_path(pos_integer(), true | false) -> string().
replay_info_path({Id, SrvId}, MakeDir) ->
    SId = integer_to_list(Id),
    id_to_dir(Id, SId, MakeDir) ++ "/replay_info_" ++ SId ++ "_" ++ binary_to_list(SrvId) ++ ".log";
replay_info_path(Id, MakeDir) ->
    SId = integer_to_list(Id),
    id_to_dir(Id, SId, MakeDir) ++ "/replay_info_" ++ SId ++ ".log".

%% @doc 战斗录像路径
-spec combat_replay_path(pos_integer(), true | false) -> string().
combat_replay_path(Id, MakeDir) ->
    SId = integer_to_list(Id),
    id_to_dir(Id, SId, MakeDir) ++ "/combat_replay_" ++ SId ++ ".log".

id_to_dir(Id, SId, MakeDir) ->
    make_dir(MakeDir, ?replay_dir),
    case sys_env:get(replay_new_mode_id) of 
        StartId when is_integer(StartId) andalso Id >= StartId -> %% 使用新版本方式
            NewId = Id div 10000,
            NewSId = integer_to_list(NewId),
            do_id_to_dir(lists:reverse("00000" ++ NewSId), 2, MakeDir, ?replay_dir);
        _ -> %% 旧版本目录处理
            do_id_to_dir(lists:reverse("00000" ++ SId), 3, MakeDir, ?replay_dir) 
    end.
do_id_to_dir(_, 0, _MakeDir, Dir) ->
    Dir;
do_id_to_dir([S1, S2 | T], N, MakeDir, Dir) ->
    NewDir = Dir ++ ["/", S2, S1],
    make_dir(MakeDir, NewDir),
    do_id_to_dir(T, N - 1, MakeDir, NewDir).

make_dir(true, Dir) ->
    case filelib:is_dir(Dir) of
        false -> file:make_dir(Dir);
        _ -> skip
    end;
make_dir(_, Dir) -> 
    Dir.
