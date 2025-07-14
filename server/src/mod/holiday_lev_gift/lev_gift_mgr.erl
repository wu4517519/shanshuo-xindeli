%%----------------------------------------------------
%% 等级限量礼包管理进程
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(lev_gift_mgr).
-behaviour(gen_server).
-export([info/1, cast/1, call/1, start_link/0, get_count/1]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-record(state, {}).
-include("common.hrl").

%% @doc 获取等级礼包领取次数
-spec get_count(pos_integer()) -> pos_integer().
get_count(Id) ->
    case catch ets:lookup(lev_gift, Id) of
        [{Id, Count}] -> Count;
        _ -> 0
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
    %% 用于统计各个礼包领取数量
    dets:open_file(lev_gift, [{file, "./dets/lev_gift.dets"}, {keypos, 1}]),
    ets:new(lev_gift, [set, named_table, public, {keypos, 1}]),
    ets:from_dets(lev_gift, lev_gift),
    State = #state{},
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    ?INFO("关闭完成"),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.
