%%----------------------------------------------------
%% 砸蛋管理进程
%%
%% @author yzq
%%----------------------------------------------------
-module(holiday_break_egg_mgr).
-behaviour(gen_server).
-export([get_log/0]).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-record(state, {}).
-include("common.hrl").
-include("holiday.hrl").
-include("break_egg.hrl").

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
    %% 日志管理进程
    dets:open_file(holiday_break_egg_log, [{file, "./dets/holiday_break_egg_log.dets"}, {keypos, 1}]),
    ets:new(holiday_break_egg_log, [set, named_table, public, {keypos, 1}]),
    dets:to_ets(holiday_break_egg_log, holiday_break_egg_log),
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

handle_call({get_env_info, CampId}, _From, State) ->
    Reply = env_info(CampId),
    {reply, Reply, State};

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info({add, Id}, State) ->
    case get_open_holiday() of
        #holiday{camp_id = CampId} ->
            List = env_info(CampId),
            {_, Count} = list_util:keyfind(Id, 1, List, {Id, 0}),
            NewCount = Count + 1,
            NewList = lists:keystore(Id, 1, List, {Id, NewCount}),
            save(CampId, NewList),
            ok;
        _ -> skip
    end,
    {noreply, State};

handle_info({add_list, Ids}, State) ->
    case get_open_holiday() of
        #holiday{camp_id = CampId} ->
            List = env_info(CampId),
            Fun = fun(Id, Acc) ->
                    case lists:keyfind(Id, 1, Acc) of
                        {Id, Count} ->
                            lists:keystore(Id, 1, Acc, {Id, Count + 1});
                        _ ->
                            lists:keystore(Id, 1, Acc, {Id, 1})
                    end
                end,
            NewList = lists:foldl(Fun, List, Ids),
            save(CampId, NewList),
            ok;
        _ -> skip
    end,
    {noreply, State};

%% 增加全服日志
handle_info({add_log, _ConnPid, AddLogs}, State) ->
    case get_open_holiday() of
        #holiday{camp_id = CampId} ->
            Logs = get_log(CampId),
            NewLogs = lists:sublist(AddLogs ++ Logs, ?egg_max_log),
            ets:insert(holiday_break_egg_log, {CampId, NewLogs}),
            role_group:pack_send(world, 16685, {2, NewLogs});
        _ ->
            ok
    end,
    {noreply, State};

handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    ?INFO("关闭完成"),
    dets:insert(holiday_break_egg_log, ets:tab2list(holiday_break_egg_log)),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%% @doc 获取日志信息
-spec get_log() -> list().
get_log() ->
    case get_open_holiday() of
        #holiday{camp_id = CampId} ->
            get_log(CampId);
        _ ->
            []
    end.
get_log(CampId) ->
    case ets:lookup(holiday_break_egg_log, CampId) of
        [{CampId, Logs}] ->
            Logs;
        _ -> []
    end.

%% 当前活动信息  {奖励ID，全服已抽取数量}
env_info(CampId) ->
    sys_env:get({?MODULE, CampId}, []).

%% @doc 保存当前信息
save(CampId, Val) ->
    sys_env:save({?MODULE, CampId}, Val).

%% @doc 获取活动数据
get_open_holiday() ->
    Bids = [?hd_3024_func_break_egg, ?hd_93024_func_break_egg, ?hd_993024_func_break_egg],
    holiday_lib:get_open_holiday(Bids).