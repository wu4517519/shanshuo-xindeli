%%----------------------------------------------------
%   通知公告
%%
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(notice_board).
-behaviour(gen_server).
-export([push/2, read/2, board/1]).
-export([reload/0, info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-record(state, {}).
-include("common.hrl").
-include("notice.hrl").
-include("role.hrl").
-include("var.hrl").
-include("gain.hrl").
-include("log.hrl").

%% @doc 推送通知信息
-spec push(#role{}, all|tuple()) -> ok.
push(Role = #role{channel = Channel, lev = Lev}, all) ->
    L = ets:tab2list(notice_board),
    Now = date:unixtime(),
    L1 = [I || I = #notice_board{start_time = StartTime, end_time = EndTime, lev = NeedLev, channel = ChannelNames} <- L, StartTime =< Now, Now < EndTime, Lev >= NeedLev, (ChannelNames =:= [] orelse lists:member(Channel, ChannelNames))],
    push(Role, {0, L1});
push(Role = #role{lev = Lev, channel = Channel}, {Type, Boards}) ->
    L = [{Board, util:if_true(var:get_var(Role, timeout, {?var_notice_board, Id}) =:= 0, ?false, ?true)}
          || Board = #notice_board{id = Id, lev = NeedLev, channel = ChannelNames} <- Boards, Lev >= NeedLev, (ChannelNames =:= [] orelse lists:member(Channel, ChannelNames))],
    sys_conn:pack_send(10950, {Type, L}),
    ok.

%% @doc 获取奖励
-spec read(#role{}, Id::pos_integer()) -> #role{}.
read(Role, Id) ->
    case ets:lookup(notice_board, Id) of
        [#notice_board{end_time = EndTime}] ->
            var:set_var(Role, {timeout, EndTime + 86400}, {?var_notice_board, Id}, date:unixtime());
        _ ->
            Role
    end.

%% @doc IFNO信息请求
info(Info) -> ?MODULE ! Info.

%% @doc CAST信息请求
cast(Info) -> gen_server:cast(?MODULE, Info).

%% 重载
reload() -> ?MODULE ! reload.

%% 通知更新
board(Id) -> ?MODULE ! {board, Id}.

%% @doc CALL同步调用
call(Info) ->
    ?CALL(?MODULE, Info).

start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

init([]) ->
    ?INFO("[~w] 正在启动...", [?MODULE]),
    process_flag(trap_exit, true),
    ets:new(notice_board, [set, named_table, public, {keypos, #notice_board.id}]),
    State = #state{},
    load(),
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

%% 重载通知
handle_info(reload, State) ->
    load(),
    {noreply, State};

%% 通知更新
handle_info({board, Id}, State) ->
    Now = date:unixtime(),
    case ets:lookup(notice_board, Id) of
        [#notice_board{start_time = StartTime}] when StartTime > Now -> %% 开始时间未到
            util:set_timer({board, Id}, min(864000, StartTime - Now), {board, Id});
        [Board = #notice_board{end_time = EndTime}] when EndTime > Now -> %% 进行中
            role_group:apply(world, {?MODULE, push, [{1, [Board]}]}),
            util:set_timer({board, Id}, min(864000, EndTime - Now), {board, Id});
        [_] -> %% 已过期
            ?DEBUG("公告过期:~w", [Id]),
            role_group:pack_send(world, 10951, {Id}),
            ets:delete(notice_board, Id);
        [] -> skip
    end,
    {noreply, State};

handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%% 加载通知
load() ->
    Now = date:unixtime(),
    ets:delete_all_objects(notice_board),
    case db:get_all("select id, type, title, summary, content, sort, lev, start_time, end_time, channel from sys_notice_board where type > 2 and end_time > ?", [Now]) of
        {ok, L} -> do_load(L, Now, []);
        _ -> skip
    end.
do_load([], Now, L) ->
    L1 = [I || I <- L, I#notice_board.start_time =< Now],
    role_group:apply(world, {?MODULE, push, [{0, L1}]});
do_load([[Id, Type, Title, Summary, Content, Sort, Lev, StartTime, EndTime, Channel] | T], Now, L) ->
    {ok, ChannelNames} = util:string_to_term(Channel),
    Board = #notice_board{id = Id, type = Type, title = Title, summary = Summary, content = Content, sort = Sort, lev = Lev, start_time = StartTime, end_time = EndTime, channel = ChannelNames},
    ets:insert(notice_board, Board),
    if
        StartTime > Now ->
            util:set_timer({board, Id}, min(864000, StartTime - Now), {board, Id});
        EndTime > Now ->
            util:set_timer({board, Id}, min(864000, EndTime - Now), {board, Id});
        true -> skip
    end,
    do_load(T, Now, [Board | L]).
