%%%-------------------------------------------------------------------
%%% @author panhao
%%% @copyright (C) 2017, <COMPANY>
%%% @doc
%%%
%%% @end
%%% Created : 23. 十月 2017 19:14
%%%-------------------------------------------------------------------
-module(c_group_control_mgr).


-behaviour(gen_server).

%% API
-export([start_link/0]).

%% gen_server callbacks
-export([init/1,
    handle_call/3,
    handle_cast/2,
    handle_info/2,
    terminate/2,
    code_change/3]).

-export([sync_srv_from_zone/3, sync_groups_to_zone/1, update_group_from_zone/1]).

-record(state, {}).

-include("group_control.hrl").
-include("common.hrl").

%%%===================================================================
%%% API
%%%===================================================================

%%--------------------------------------------------------------------
%% @doc
%% Starts the server
%%
%% @end
%%--------------------------------------------------------------------
-spec(start_link() ->
    {ok, Pid :: pid()} | ignore | {error, Reason :: term()}).
start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

sync_srv_from_zone(SrvId, GroupId, SrvName) ->
    gen_server:cast(?MODULE, {sync_srv_from_zone, SrvId, GroupId, SrvName}).

sync_groups_to_zone(SrvId) ->
    gen_server:cast(?MODULE, {sync_groups_to_zone, SrvId}).

update_group_from_zone(GroupControl) ->
    gen_server:cast(?MODULE, {update_group_from_zone, GroupControl}).

%%%===================================================================
%%% gen_server callbacks
%%%===================================================================

%%--------------------------------------------------------------------
%% @private
%% @doc
%% Initializes the server
%%
%% @spec init(Args) -> {ok, State} |
%%                     {ok, State, Timeout} |
%%                     ignore |
%%                     {stop, Reason}
%% @end
%%--------------------------------------------------------------------
-spec(init(Args :: term()) ->
    {ok, State :: #state{}} | {ok, State :: #state{}, timeout() | hibernate} |
    {stop, Reason :: term()} | ignore).
init([]) ->
    dets:open_file(group_control, [{file, "./dets/group_control_info.dets"}, {keypos, #group_control.id}, {type, set}]),
    ets:new(group_control, [set, named_table, public, {keypos, #group_control.id}]),
    ets:from_dets(group_control, group_control),
    {ok, #state{}}.

%%--------------------------------------------------------------------
%% @private
%% @doc
%% Handling call messages
%%
%% @end
%%--------------------------------------------------------------------
-spec(handle_call(Request :: term(), From :: {pid(), Tag :: term()},
    State :: #state{}) ->
    {reply, Reply :: term(), NewState :: #state{}} |
    {reply, Reply :: term(), NewState :: #state{}, timeout() | hibernate} |
    {noreply, NewState :: #state{}} |
    {noreply, NewState :: #state{}, timeout() | hibernate} |
    {stop, Reason :: term(), Reply :: term(), NewState :: #state{}} |
    {stop, Reason :: term(), NewState :: #state{}}).
handle_call(_Request, _From, State) ->
    {reply, ok, State}.

%%--------------------------------------------------------------------
%% @private
%% @doc
%% Handling cast messages
%%
%% @end
%%--------------------------------------------------------------------
-spec(handle_cast(Request :: term(), State :: #state{}) ->
    {noreply, NewState :: #state{}} |
    {noreply, NewState :: #state{}, timeout() | hibernate} |
    {stop, Reason :: term(), NewState :: #state{}}).
handle_cast({sync_srv_from_zone, SrvId, 0, _SrvName}, State) ->
    case ets:lookup(group_control, SrvId) of
        [] -> ok;
        [#group_control{group_id = GroupId}] ->
            notice_server_del_to_groups(GroupId, SrvId),
            delete_ets(SrvId)
    end,
    {noreply, State};

handle_cast({sync_srv_from_zone, SrvId, GroupId, SrvName}, State) ->
    case ets:lookup(group_control, SrvId) of
        [#group_control{group_id = GroupId}] -> ok;
        [#group_control{group_id = OldGroupId}] ->
            notice_server_del_to_groups(OldGroupId, SrvId),
            Group = init_group_control(SrvId, GroupId, SrvName),
            update_ets(Group),
            notice_server_add_to_groups(GroupId, Group);
        [] ->
            Group = init_group_control(SrvId, GroupId, SrvName),
            update_ets(Group),
            notice_server_add_to_groups(GroupId, Group)
    end,
    {noreply, State};


handle_cast({sync_groups_to_zone, SrvId}, State) ->
    Groups = case ets:lookup(group_control, SrvId) of
        [] -> [];
        [#group_control{group_id = GroupId}] ->
            srv_of_group(GroupId)
    end,
    notice_groups_to_zone(SrvId, Groups),
    {noreply, State};

handle_cast({update_group_from_zone, GroupControl = #group_control{group_id = GroupId}}, State) ->
    update_ets(GroupControl),
    Groups0 = srv_of_group(GroupId),
    NewGroups =
        case is_all_srv_finish(Groups0) of
            true ->
                Now = date:unixtime(),
                Groups1 = [G#group_control{step = Step + 1, is_finished = false, is_auto = false, time = Now}||
                    G = #group_control{step = Step} <- Groups0],
                update_ets(Groups1),
                Groups1;
            false ->
                Groups0
        end,
    [notice_groups_to_zone(SrvId, NewGroups) || #group_control{id = SrvId}<- NewGroups],
    {noreply, State};


handle_cast(_Request, State) ->
    ?ERR("handle cast not process ~w",[_Request]),
    {noreply, State}.

%%--------------------------------------------------------------------
%% @private
%% @doc
%% Handling all non call/cast messages
%%
%% @spec handle_info(Info, State) -> {noreply, State} |
%%                                   {noreply, State, Timeout} |
%%                                   {stop, Reason, State}
%% @end
%%--------------------------------------------------------------------
-spec(handle_info(Info :: timeout() | term(), State :: #state{}) ->
    {noreply, NewState :: #state{}} |
    {noreply, NewState :: #state{}, timeout() | hibernate} |
    {stop, Reason :: term(), NewState :: #state{}}).



handle_info(_Info, State) ->
    {noreply, State}.

%%--------------------------------------------------------------------
%% @private
%% @doc
%% This function is called by a gen_server when it is about to
%% terminate. It should be the opposite of Module:init/1 and do any
%% necessary cleaning up. When it returns, the gen_server terminates
%% with Reason. The return value is ignored.
%%
%% @spec terminate(Reason, State) -> void()
%% @end
%%--------------------------------------------------------------------
-spec(terminate(Reason :: (normal | shutdown | {shutdown, term()} | term()),
    State :: #state{}) -> term()).
terminate(_Reason, _State) ->
    ok.

%%--------------------------------------------------------------------
%% @private
%% @doc
%% Convert process state when code is changed
%%
%% @spec code_change(OldVsn, State, Extra) -> {ok, NewState}
%% @end
%%--------------------------------------------------------------------
-spec(code_change(OldVsn :: term() | {down, term()}, State :: #state{},
    Extra :: term()) ->
    {ok, NewState :: #state{}} | {error, Reason :: term()}).
code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%%%===================================================================
%%% Internal functions
%%%===================================================================
delete_ets(SrvId) ->
    ets:delete(group_control, SrvId),
    dets:delete(group_control, SrvId).

update_ets(Group) ->
    ets:insert(group_control, Group),
    dets:insert(group_control,  Group).

init_group_control(SrvId, GroupId, SrvName) ->
    #group_control{group_id = GroupId, id = SrvId, time = date:unixtime(), val = 0, name = SrvName}.

srv_of_group(GroupId) ->
    ets:match_object(group_control, #group_control{group_id = GroupId, _ = '_'}).

notice_server_del_to_groups(GroupId, SrvId) ->
    [cluster_lib:cast(TargetSrvId, group_control_mgr, server_del, [SrvId])
        || #group_control{id = TargetSrvId} <- srv_of_group(GroupId), TargetSrvId =/= SrvId].

notice_server_add_to_groups(GroupId, Group = #group_control{id = SrvId}) ->
    [cluster_lib:cast(TargetSrvId, group_control_mgr, server_add, [Group])
        || #group_control{id = TargetSrvId} <- srv_of_group(GroupId), TargetSrvId =/= SrvId].

notice_groups_to_zone(SrvId, Groups) ->
    cluster_lib:cast(SrvId, group_control_mgr, reset_groups, [Groups]).

is_all_srv_finish(Groups) ->
    lists:all(fun(#group_control{is_finished = IsFinished})  ->
        IsFinished =:= true
    end, Groups).
