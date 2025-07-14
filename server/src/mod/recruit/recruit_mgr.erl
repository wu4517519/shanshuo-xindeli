%%%-------------------------------------------------------------------
%%% @author liwl <>
%%% @copyright (C) 2018, liwl
%%% @doc
%%% 召唤进程
%%% @end
%%% Created : 17 May 2018 by liwl <>
%%%-------------------------------------------------------------------
-module(recruit_mgr).

-behaviour(gen_server).

%% API
-export([start_link/0
        ,call/1
        ,lookup/1
        ,lookup_holiday/1
        ,lookup_holiday_sprite/1
        ,lookup/2
        ,save/1
        ,save_holiday/1
        ,save_holiday_sprite/1
        ,save/2
        ,delete/1
        ,delete_holiday/1
        ,delete_holiday_sprite/1
        ,delete/2
        ,gm_check_info/0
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

%% @doc 用于查看2019/10/8精英赛召唤bug影响范围
gm_check_info() ->
    Fun = fun(#recruit_limit{key = {{Id, Sid}, CampId}, info = LimitInfo}, Acc) ->
        case CampId == 46022 of
            true ->
                IdLimit1 = maps:get(1060, LimitInfo, undefined1),
                IdLimit2 = maps:get(1062, LimitInfo, undefined2),
                case IdLimit1 == IdLimit2 of
                    true ->
                        ?P("id:{~w, ~ts}  数据:~w~n", [Id, Sid, IdLimit2]),
                        Acc;
                    _ ->
                        Acc
                end;
            _ ->
                Acc
        end
    end,
    ets:foldl(Fun, [], ?recruit_limit_holiday_tab).

%% @doc 查找数据
-spec lookup({RoleId :: tuple(), GroupId :: integer()}) -> {ok, Obj :: #recruit_limit{}}.
lookup(Key) ->
    lookup(?recruit_limit_tab, Key).

-spec lookup_holiday({RoleId :: tuple(), CampId :: integer()}) -> {ok, Obj :: #recruit_limit{}}.
lookup_holiday(Key) ->
    lookup(?recruit_limit_holiday_tab, Key).

-spec lookup_holiday_sprite({RoleId :: tuple(), CampId :: integer()}) -> {ok, Obj :: #recruit_limit{}}.
lookup_holiday_sprite(Key) ->
    lookup(?holiday_sprite_lottery_tab, Key).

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
    save(?recruit_limit_tab, Objs).

-spec save_holiday(#recruit_limit{} | [#recruit_limit{}]) -> ok | false.
save_holiday(Objs) ->
    save(?recruit_limit_holiday_tab, Objs).

-spec save_holiday_sprite(#recruit_limit{} | [#recruit_limit{}]) -> ok | false.
save_holiday_sprite(Objs) ->
    save(?holiday_sprite_lottery_tab, Objs).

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
    delete(?recruit_limit_tab, Key).

-spec delete_holiday({RoleId :: tuple(), GroupId :: integer()}) -> ok | false.
delete_holiday(Key) ->
    delete(?recruit_limit_holiday_tab, Key).

-spec delete_holiday_sprite({RoleId :: tuple(), GroupId :: integer()}) -> ok | false.
delete_holiday_sprite(Key) ->
    delete(?holiday_sprite_lottery_tab, Key).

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

%% @doc CALL同步调用
call(Info) ->
    ?CALL(?MODULE, Info).

%% @doc 启动召唤进程
start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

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

%% 控制活动全服暴击
handle_call({add, CampId, Times}, _From, State) ->
    OldTimes = sys_env:get({holiday_recruit, CampId}, 0),
    NewTimes = OldTimes + Times,
    sys_env:save({holiday_recruit, CampId}, NewTimes),
    {reply, {OldTimes, NewTimes}, State};
handle_call({add_sprite, CampId, Times}, _From, State) ->
    OldTimes = sys_env:get({holiday_sprite_lottery, CampId}, 0),
    NewTimes = OldTimes + Times,
    sys_env:save({holiday_sprite_lottery, CampId}, NewTimes),
    {reply, {OldTimes, NewTimes}, State};
handle_call(_Request, _From, State) ->
    Reply = ok,
    {reply, Reply, State}.

handle_cast(_Request, State) ->
    {noreply, State}.

handle_info(_Info, State) ->
    {noreply, State}.

terminate(Reason, _State) ->
    util:close_dets(?recruit_limit_tab),
    util:close_dets(?recruit_limit_holiday_tab),
    util:close_dets(?holiday_sprite_lottery_tab),
    ?INFO("[~w]完成关闭:~w", [?MODULE, Reason]),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%%%===================================================================
%%% Internal functions
%%%===================================================================

%% @doc 载入召唤随机数据
load_data() ->
    {ok, ?recruit_limit_tab} = dets:open_file(?recruit_limit_tab, [{file, ?recruit_limit_tab_path}, {keypos, #recruit_limit.key}]),
    ?recruit_limit_tab = ets:new(?recruit_limit_tab, [set, named_table, public, {keypos, #recruit_limit.key}]),
    {ok, ?recruit_limit_holiday_tab} = dets:open_file(?recruit_limit_holiday_tab, [{file, ?recruit_limit_holiday_tab_path}, {keypos, #recruit_limit.key}]),  %% 活动存储召唤数据，可以定时删除
    ?recruit_limit_holiday_tab = ets:new(?recruit_limit_holiday_tab, [set, named_table, public, {keypos, #recruit_limit.key}]),
    {ok, ?holiday_sprite_lottery_tab} = dets:open_file(?holiday_sprite_lottery_tab, [{file, ?holiday_sprite_lottery_tab_path}, {keypos, #recruit_limit.key}]),  %% 活动存储召唤数据，可以定时删除
    ?holiday_sprite_lottery_tab = ets:new(?holiday_sprite_lottery_tab, [set, named_table, public, {keypos, #recruit_limit.key}]),
    ok.
