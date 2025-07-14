%%%-------------------------------------------------------------------
%%% @author liwl <>
%%% @copyright (C) 2018, liwl
%%% @doc
%%% 召唤进程
%%% @end
%%% Created : 17 May 2018 by liwl <>
%%%-------------------------------------------------------------------
-module(holy_eqm_lottery_mgr).

-behaviour(gen_server).

%% API
-export([start_link/0
        ,info/1
        ,call/1
        ,lookup/1
        ,lookup/2
        ,save/1
        ,save/2
        ,delete/1
        ,delete/2
        ,get_log/1
        ]).

%% gen_server callbacks
-export([init/1, handle_call/3, handle_cast/2, handle_info/2,
         terminate/2, code_change/3]).

%% Headers
-include("common.hrl").
-include("recruit.hrl").

-record(state, {}).

%%%===================================================================
%%% API
%%%===================================================================

%% @doc 查找数据
-spec lookup({RoleId :: tuple(), GroupId :: integer()}) -> {ok, Obj :: #recruit_limit{}}.
lookup(Key) ->
    lookup(?holy_eqm_lottery_tab, Key).

-spec lookup(atom(), term()) -> {ok, Obj :: term()}.
lookup(Tab, Key) ->
    try
        case ets:lookup(Tab, Key) of
            [Obj] -> {ok, Obj};
            _ ->
                case dets:lookup(Tab, Key) of
                     [Obj] ->
                         ets:insert(Tab, Obj),
                         {ok, Obj};
                     [] -> false
                 end
        end
    catch
        Type:Err ->
            ?ERR("查找[Tab:~w]数据错误[Type:~w][Err:~w][Key:~w]", [Tab, Type, Err, Key]),
            false
    end.

%% @doc 保存数据
-spec save(#recruit_limit{} | [#recruit_limit{}]) -> ok | false.
save(Objs) ->
    save(?holy_eqm_lottery_tab, Objs).

-spec save(atom(), term() | [term()]) -> ok | false.
save(Tab, Objs) ->
    try
        ets:insert(Tab, Objs),
        dets:insert(Tab, Objs),
        ok
    catch
        Type:Err ->
            ?ERR("保存[Tab:~w]数据错误[Type:~w][Err:~w][Objs:~w]", [Tab, Type, Err, Objs]),
            false
    end.

%% @doc 删除数据
-spec delete({RoleId :: tuple(), GroupId :: integer()}) -> ok | false.
delete(Key) ->
    delete(?holy_eqm_lottery_tab, Key).

-spec delete(atom(), term()) -> ok | false.
delete(Tab, Key) ->
    try
        ets:delete(Tab, Key),
        dets:delete(Tab, Key),
        ok
    catch
        Type:Err ->
            ?ERR("删除[Tab:~w]数据错误[Type:~w][Err:~w][Key:~w]", [Tab, Type, Err, Key]),
            false
    end.

%% @doc IFNO信息请求
info(Info) -> ?MODULE ! Info.

%% @doc CALL同步调用
call(Info) ->
    ?CALL(?MODULE, Info).

%% @doc 启动召唤进程
start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

%% 获取日志
-spec get_log(pos_integer()) -> #recruit_limit{}.
get_log(GroupId) ->
    case lookup({lottery_logs, GroupId}) of
        {ok, RecruitLimit = #recruit_limit{}} ->
            RecruitLimit;
        _ ->
            Info = #{
                logs => []                 % 上次被抽中时，draw_times的次数
            },
            #recruit_limit{key = {lottery_logs, GroupId}, info = Info}
    end.

%%%===================================================================
%%% gen_server callbacks
%%%===================================================================

init([]) ->
    ?INFO("[~w]正在启动...", [?MODULE]),
    process_flag(trap_exit, true),
    case catch load_data() of
        ok ->
            ?INFO("[~w]启动完成", [?MODULE]),
            {ok, #state{}};
        Err ->
            ?ERR("[~w]启动失败[Err:~w]", [?MODULE, Err]),
            {stop, abnormal}
    end.

handle_call(_Request, _From, State) ->
    Reply = ok,
    {reply, Reply, State}.

handle_cast(_Request, State) ->
    {noreply, State}.

%% 增加全服日志
handle_info({add_log, _ConnPid, GroupId, AddLogs}, State) ->
    Limit = #recruit_limit{info = Info} = get_log(GroupId),
    Logs = maps:get(logs, Info, []),
    NewLogs = lists:sublist(AddLogs ++ Logs, ?holy_eqm_lottery_max_log),
    NewInfo = Info#{logs => NewLogs},
    save(Limit#recruit_limit{info = NewInfo}),
    role_group:pack_send(world, 25218, {2, GroupId, NewLogs}),
    {noreply, State};
handle_info(_Info, State) ->
    {noreply, State}.

terminate(Reason, _State) ->
    util:close_dets(?holy_eqm_lottery_tab),
    ?INFO("[~w]完成关闭:~w", [?MODULE, Reason]),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%%%===================================================================
%%% Internal functions
%%%===================================================================

%% @doc 载入召唤随机数据
load_data() ->
    {ok, ?holy_eqm_lottery_tab} = dets:open_file(?holy_eqm_lottery_tab, [{file, ?holy_eqm_lottery_tab_path}, {keypos, #recruit_limit.key}]),
    ?holy_eqm_lottery_tab = ets:new(?holy_eqm_lottery_tab, [set, named_table, public, {keypos, #recruit_limit.key}]),
    ok.
