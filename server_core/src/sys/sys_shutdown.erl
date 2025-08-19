%%----------------------------------------------------
%% 系统关闭程序
%%
%% @author yankai
%% @end
%%----------------------------------------------------
-module(sys_shutdown).

-behaviour(gen_server).

-export([start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).

-include("common.hrl").

-record(state, {}).

%%----------------------------------------------------
%% 对外接口
%%----------------------------------------------------

%% 启动
-spec start_link() -> {ok, pid()} | ignore | {error, term()}.
start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

%%----------------------------------------------------
%% 内部实现
%%----------------------------------------------------

init([]) ->
    ?INFO("[~w] 正在启动...", [?MODULE]),
    process_flag(trap_exit, true),
    State = #state{},
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info(_Info, State) ->
    {noreply, State}.

terminate(shutdown, _State) ->
    ?INFO("[~w] 正在关闭...", [?MODULE]),
    ?INFO("踢所有玩家下线"),
    %% 踢所有在线角色下线，防止连进来时某些管理进程关闭而导致登录错误
    Bin = proto_lib:pack(10310, {?true, ?T("服务器正在进行版本更新，确认后将重启游戏")}),
    role_group:send(world, Bin),
    role_query:kick_all_offline(),
    ?INFO("[~w] 关闭完成", [?MODULE]),
    ok;
terminate(_Reason, _State) ->
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%%----------------------------------------------------
%% 私有函数
%%----------------------------------------------------
