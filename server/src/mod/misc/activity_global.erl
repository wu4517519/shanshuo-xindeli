%% ---------------------------------------
%% 活动图标
%% @author cayleung@gmail.com
%% @author liuwenqiang
%% @end
%% ---------------------------------------
-module(activity_global).
-behaviour(gen_server).
-export([start_link/0, stop/0, init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).

-export([
        get_activity/1
        ,get_activity/2
        ,send_all_activity/1
        ,set_and_push/3
        ,set_and_push/4
        ,set_and_push/5
        ,set_activity/3
        ,set_activity/4
        ,set_activity/1
        ,broadcast_activity/2
        ,activity_data/2
    ]
).

-include("common.hrl").
-include("activity.hrl").
-include("role.hrl").
-define(ets_name_activity, activity).

%% @doc 获取所有/某个活动状态
-spec get_activity(all|non_neg_integer()) -> list() | undefined | #activity{}.
get_activity(ActId) when is_integer(ActId) ->
    case catch ?lgs_call({get_activity, ActId}) of
        AC when is_record(AC, activity) -> AC;
        _ -> undefined
    end;
get_activity(all) ->
    case catch ?lgs_call({get_activity, all}) of
        L when is_list(L) -> L;
        _ -> []
    end.

%% @doc 获取活动信息
-spec get_activity(non_neg_integer(), status|data) -> any().
get_activity(ActId, status) ->
    case ets:lookup(?ets_name_activity, ActId) of
        [#activity{status = Status}] -> Status;
        _ -> 0
    end;
get_activity(ActId, data) ->
    case ets:lookup(?ets_name_activity, ActId) of
        [#activity{data = Data}] -> Data;
        _ -> [0]
    end.

%% @doc 向玩家发送所有活动状态
-spec send_all_activity(#role{}) -> ok.
send_all_activity(Role) ->
    case catch ?lgs_call({get_activity, all}) of
        L when is_list(L) ->
            Now = date:unixtime(),
            NewL = [{AC#activity.id, AC#activity.status, activity_data(AC, Now), AC#activity.ext_args} || AC <- L],
            role:pack_send(Role, 10922, {NewL});
        _ ->
            role:pack_send(Role, 10922, {[]})
    end.

%% 设置并推送
-spec set_and_push(non_neg_integer(), non_neg_integer(), list()) -> ok.
set_and_push(ActId, StateNum, Data) ->
    set_activity(#activity{id=ActId, status=StateNum, data=Data}),
    role_group:send(world, proto_lib:pack(10923, {ActId, StateNum, Data, []})).
set_and_push(ActId, StateNum, Data, ExtList) when is_list(ExtList) ->
    set_activity(#activity{id=ActId, status=StateNum, data=Data, ext_args = ExtList}),
    role_group:send(world, proto_lib:pack(10923, {ActId, StateNum, Data, ExtList}));
set_and_push(ActId, StateNum, Data, Group) -> %% 需要同一进程内处理 同组只保留最后一个图标
    set_and_push(ActId, StateNum, Data, Group, []). %% 需要同一进程内处理 同组只保留最后一个图标
set_and_push(ActId, StateNum, Data, Group, ExtList) -> %% 需要同一进程内处理 同组只保留最后一个图标
    case put({activity_global_group, Group}, ActId) of 
        OldActId when is_integer(OldActId) andalso OldActId =/= ActId andalso OldActId > 0 ->
            role_group:pack_send(world, 10923, {OldActId, ?activity_status_end, [0], []});
        _ -> pass 
    end,
    case ActId > 0 of
        true ->
            set_activity(#activity{id=ActId, status=StateNum, data=Data, ext_args = ExtList}),
            role_group:pack_send(world, 10923, {ActId, StateNum, Data, ExtList});
        _ -> pass 
    end.

%% @doc 设置活动状态
-spec set_activity(non_neg_integer(), non_neg_integer(), list()) -> ok.
set_activity(ActId, StateNum, Data) when is_integer(ActId),is_integer(StateNum),is_list(Data)  ->
    set_activity(#activity{id=ActId, status=StateNum, data=Data}).
set_activity(ActId, StateNum, Data, ExtList) when is_integer(ActId),is_integer(StateNum),is_list(Data)  ->
    set_activity(#activity{id=ActId, status=StateNum, data=Data, ext_args = ExtList}).

%% @doc 设置活动
-spec set_activity(#activity{}) -> ok.
set_activity(AC) when is_record(AC, activity) ->
    ?lgs_cast({set_activity, AC}).

%% @doc 广播活动状态
-spec broadcast_activity(non_neg_integer(), world|{guild,guild_id()}) -> ok.
broadcast_activity(ActId, Where) when is_integer(ActId) ->
    case get_activity(ActId) of
        undefined -> skip;
        AC ->
            Data = activity_data(AC, date:unixtime()),
            case Where of
                world ->
                    role_group:pack_send(world, 10923, {AC#activity.id, AC#activity.status, Data, AC#activity.ext_args});
                {guild, GID} ->
                    guild_member:pack_send(GID, all, 10923, {AC#activity.id, AC#activity.status, Data, AC#activity.ext_args});
                _ -> ignore
            end
    end.

%% @doc 根据不同活动获取data（发送前对参数初始化
-spec activity_data(#activity{}, non_neg_integer()) -> list().
activity_data(AC, _Now) ->
    AC#activity.data.

start_link() ->
    ?INFO("开始启动..."),
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

stop() -> ok.

init([]) ->
    ets:new(?ets_name_activity, [{keypos, #activity.id}, named_table, public, set]),
    {ok, undefined}.

handle_call({get_activity, all}, _From, State) ->
    {reply, ets:tab2list(?ets_name_activity), State};

handle_call({get_activity, ActivitiesId}, _From, State) ->
    case ets:lookup(?ets_name_activity, ActivitiesId) of
        [] -> {reply, undefined, State};
        [AC] -> {reply, AC, State}
    end;
handle_call(_Request, _From, State) ->
    {reply, ok, State}.

handle_cast({set_activity, AC = #activity{id = Id, status = Status}}, State) ->
    case Status of
        ?activity_status_end -> ets:delete(?ets_name_activity, Id);
        _ -> ets:insert(?ets_name_activity, AC)
    end,
    {noreply, State};

handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info(loop_daily, State) ->
    {noreply, State};

%% 用于更新每日活动活动开启或关闭状态
handle_info({daily_act_state, ActId, Flag}, State) ->
    ActIds = sys_env:get(daily_act_state, []),
    case Flag of
    act_start ->
        case lists:member(ActId, ActIds) of
        false -> sys_env:set(daily_act_state, [ActId|ActIds]); %% 不需要保存数据库
        _ -> ignore
        end;
    _ ->
        ActIds2 = lists:delete(ActId, ActIds),
        sys_env:set(daily_act_state, ActIds2)  %% 不需要保存数据库
    end,
    {noreply, State};

handle_info(_Info, State) ->
    {noreply, State}.

terminate(normal, _State) ->
    ok;
terminate(_Reason, _State) ->
    ?INFO("开始关闭:~w", [_Reason]),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.
