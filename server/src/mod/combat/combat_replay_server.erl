%%%-------------------------------------------------------------------
%%% @author panhao
%%% @copyright (C) 2017, <COMPANY>
%%% @doc
%%%
%%% @end
%%% Created : 22. 六月 2017 9:57
%%%-------------------------------------------------------------------
-module(combat_replay_server).


-behaviour(gen_server).

%% API
-export([start/4]).

%% gen_server callbacks
-export([init/1,
    handle_call/3,
    handle_cast/2,
    handle_info/2,
    terminate/2,
    code_change/3]).

-export([load_map_finish/2,
        take_ready/2,
        round_begin_play_over/2,
        play_over/2,
        disconnect/1,
        quit_replay/2

]).



-record(state, {role_id = {}, conn_pid = none, role_pid = none, replay = none, last_cmd = 0, mate_list = []}).

-include("combat_replay.hrl").
-include("role.hrl").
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
start(RoleId, RolePid, ConnPid, CombatReplay) ->
    gen_server:start(?MODULE, [RoleId, RolePid, ConnPid, CombatReplay], []).

load_map_finish(RePlayPid, Rid) ->
    RePlayPid ! {load_map_finish, Rid}.

take_ready(ReplayPid, Rid) ->
    ReplayPid ! {take_ready, Rid}.

round_begin_play_over(ReplayPid, Rid) ->
    ReplayPid ! {round_begin_play_over, Rid}.

play_over(ReplayPid, Rid) ->
    ReplayPid ! {play_over, Rid}.

disconnect(Role) ->
    ReplayPid = element(#role.combat_replay_pid, Role),
    case is_pid(ReplayPid) andalso is_process_alive(ReplayPid) of
        true ->
            ReplayPid ! {disconnect, element(#role.id, Role)};
        false ->
            pass
    end,
    setelement(#role.combat_replay_pid, Role, 0).

quit_replay(ReplayPid, Rid) ->
    ReplayPid ! {quit_replay, Rid}.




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
init([RoleId, RolePid, ConnPid, CombatReplay]) ->
    self() ! start,
    put(round, 0),
    {ok, #state{role_id = RoleId, role_pid = RolePid, conn_pid = ConnPid, replay = CombatReplay}}.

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

handle_cast(_Request, State) ->
    ?INFO("msg ~w not to handle ~w,~w",[_Request, State#state.role_id, State#state.last_cmd]),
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
handle_info(start, State = #state{replay = Replay = #combat_replay{combat_plays = Plays}}) ->
    <<MateLen:32, MateBin:MateLen/binary, T/binary>> = zlib:uncompress(Plays),
    MateList = proto_lib:unpack_code_mate(MateBin),
    case send_play(State#state{mate_list = MateList, replay = Replay#combat_replay{combat_plays = T}}) of
        {ok, NewState} ->
            set_timeout(NewState),
            {noreply, NewState};
        stop ->
            {stop, normal, State}
    end;

handle_info({load_map_finish, Rid}, State = #state{last_cmd = 20000, role_id = Rid}) ->
    case send_play(State) of
        {ok, NewState} ->
            set_timeout(NewState),
            {noreply, NewState};
        stop ->
            {stop, normal, State}
    end;

handle_info({take_ready, Rid}, State = #state{last_cmd = LastCmd, role_id = Rid}) when LastCmd =:= 20027 orelse LastCmd =:= 20020->
    case send_play(State) of
        {ok, NewState} ->
            set_timeout(NewState),
            {noreply, NewState};
        stop ->
            {stop, normal, State}
    end;

handle_info({round_begin_play_over, Rid}, State = #state{last_cmd = 20002, conn_pid = ConnPid, role_id = Rid, replay = #combat_replay{combat_type = CombatType}}) ->
    case send_play(State) of
        {ok, NewState} ->
            ActionCount = put(round, get(round) + 1) + 1,
            %% case combat_type_data:is_use_balance_mode(CombatType) of
            %%     0 -> false;
            %%     Type ->
            %%         case combat_type_data:get_balance_msg({Type, ActionCount}) of
            %%             <<>> -> false;
            %%             Msg ->
            %%                 sys_conn:pack_send(ConnPid, 12741, {Msg}) 
            %%         end 
            %% end,
            set_timeout(NewState),
            {noreply, NewState};
        stop ->
            {stop, normal, State}
    end;

handle_info({play_over, Rid}, State = #state{last_cmd = 20004, role_id = Rid}) ->
    case send_play(State) of
        {ok, NewState} ->
            set_timeout(NewState),
            {noreply, NewState};
        stop ->
            {stop, normal, State}
    end;

handle_info({disconnect, Rid}, State = #state{role_id = Rid}) ->
    {stop, normal, State};

handle_info({quit_replay, Rid}, State = #state{conn_pid = ConnPid, role_id = Rid, replay = #combat_replay{combat_type = CombatType}}) ->
    combat_end:send_combat_end_with_no_window(ConnPid, CombatType + 1000),
    {stop, normal, State};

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
terminate(_Reason, _State = #state{role_pid = Pid}) ->
    role:apply(async, Pid, {fun(Role) -> {ok, setelement(#role.combat_replay_pid, Role, 0)} end}),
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

send_play(#state{conn_pid = ConnPid, replay = #combat_replay{combat_type = CombatType, combat_plays = <<>>}}) ->
    combat_end:send_combat_end_with_no_window(ConnPid, CombatType + 1000),
    stop;
send_play(State = #state{mate_list = MateList, conn_pid = ConnPid, replay = CombatReplay = #combat_replay{combat_plays = <<Len:32, Packet:Len/binary, Plays/binary>>}}) ->
    <<Cmd:16, _Data/binary>> = Packet,
    NewPacket = proto_lib:repack(Packet, MateList),
    sys_conn:send(ConnPid, <<(byte_size(NewPacket)):32, NewPacket/binary>>),
    {ok, State#state{last_cmd = Cmd, replay = CombatReplay#combat_replay{combat_plays = Plays}}}.

%% @doc 设置timeout
set_timeout(#state{last_cmd = Cmd, role_id = RoleId}) -> 
    case Cmd of 
        20000 -> util:set_ms_timer(timer, 1, {load_map_finish, RoleId});
        20002 -> util:set_ms_timer(timer, 15000, {round_begin_play_over, RoleId});
        20004 -> util:set_ms_timer(timer, 50000, {play_over, RoleId});
        20020 -> util:set_ms_timer(timer, 5000, {take_ready, RoleId});
        20027 -> util:set_ms_timer(timer, 5000, {take_ready, RoleId});
        _ -> skip 
    end.


