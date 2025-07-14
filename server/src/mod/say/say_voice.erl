%%----------------------------------------------------
%% 语音缓存
%% 
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(say_voice).
-behaviour(gen_server).
-export([
        add/4
        ,find/2
    ]).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-record(state, {next_id = 1}).
-include("common.hrl").
%% -include("say_lang.hrl").
-define(SAY_VOICE_MAX, 10000). %% 最大缓存
-define(SAY_VOICE_LEN, 100).   %% 最大ETS缓存
-define(SAY_VOICE_DIR, <<"./voice">>).  %% 语音目录

%% 增加语音到缓存
add(SrvId, Voice, Time, Type) ->
    case call(get_id) of
        {ok, VoiceId} ->
            RollId = to_roll_id(VoiceId),
            ets:insert(say_voice_cache, {{SrvId, RollId}, Voice, Time, Type}),
            cast({add_suc, SrvId, VoiceId}),
            {ok, SrvId, VoiceId};
        _ ->
            {error, ?T("系统繁忙")}
    end.

%% 查找缓存语音
find(SrvId, VoiceId) ->
    case catch ets:lookup(say_voice_cache, {SrvId, to_roll_id(VoiceId)}) of
        [{_, Voice, Time, Type}] ->
            {ok, Time, Voice, Type};
        [{_, File}] ->
            case file:read_file(File) of
                {ok, Bin} -> {ok, Bin};
                _ -> {error, ?T("读取语音失败")}
            end;
        _ ->
            ?INFO("===~s ==> ~w", [SrvId, VoiceId]),
            {error, ?T("获取语音失败")}
    end.

%% @doc IFNO信息请求
info(Info) -> ?MODULE ! Info.

%% @doc CAST信息请求
cast(Info) -> gen_server:cast(?MODULE, Info).

%% @doc CALL同步调用
call(Info) ->
    ?CALL(?MODULE, Info).

start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

init([]) ->
    ?INFO("[~w] 正在启动...", [?MODULE]),
    process_flag(trap_exit, true),
    State = #state{},
    put(srv_id, sys_lib:srv_id()),
    put(path, util:fbin("~s/~s", [?SAY_VOICE_DIR, get(srv_id)])),
    make_dir(?SAY_VOICE_DIR),
    make_dir(get(path)),
    ets:new(say_voice_cache, [set, named_table, public, {keypos, 1}]),
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

handle_call(get_id, _From, State = #state{next_id = NextId}) ->
    {reply, {ok, NextId}, State#state{next_id = NextId + 1}};

handle_call(_Request, _From, State) ->
    {noreply, State}.

%% 增加语音缓存成功
handle_cast({add_suc, SrvId, Id}, State) ->
    Path = get(path),
    spawn(fun() -> save_to_dist(SrvId, Id, Path) end),
    {noreply, State};

handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    ?INFO("开始关闭", []),
    ?INFO("关闭完成", []),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%% 转换成ets_id
to_roll_id(Id) -> Id rem ?SAY_VOICE_MAX.

%% 增加语音处理
save_to_dist(SrvId, Id, Path) when Id > ?SAY_VOICE_LEN ->
    RollId = to_roll_id(Id - ?SAY_VOICE_LEN),
    case catch ets:lookup(say_voice_cache, {SrvId, RollId}) of
        [{_, Voice, Time, Type}] ->
            case sys_conn:pack(12726, {SrvId, RollId, Time, Voice, Type}) of
                {ok, Bin} ->
                    File = to_file(Path, SrvId, RollId),
                    case file:write_file(File, Bin) of
                        ok ->
                            ets:insert(say_voice_cache, {{SrvId, RollId}, File});
                        _ -> 
                            ok 
                    end;
                _ ->
                    ok 
            end;
        _ ->
            ok
    end;
save_to_dist(_SrvId, _Id, _Path) -> ok.

to_file(Path, SrvId, Id) ->
    util:fbin("~s/~s_~w.dat", [Path, SrvId, Id]).

make_dir(Dir) ->
    case filelib:is_dir(Dir) of
        true -> ok;
        _ ->
            ok = file:make_dir(Dir)
    end.
