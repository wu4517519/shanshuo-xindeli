%%----------------------------------------------------
%  角色机器人数据
%%
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(role_robot).
-behaviour(gen_server).
-export([
    login/1
    ,logout/1
    ,get_combat_objects/2
    ,get_combat_objects/3
    ,to_fight_objects/2
    ,get_partner/2
    ,get_partner/3
    ,sync_role/1
    ,get_role/1
    ,get_role/2
    ,lookup/1
    ,print/0
]).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-record(state, {del_id = 0, add_id = 0}).
-include("common.hrl").
-include("role.hrl").
-include("partner.hrl").
-include("attr.hrl").
-include("combat.hrl").
-define(role_robot_cache_max, 3000).        %% 最大缓存数量
-define(role_robot_loop_tick, ?minu_ms(10)). %% 定时检查时间
-define(role_robot_keep_time, ?minu_s(300)).  %% 最大缓存时间
-define(role_robot_min_lev, 8).              %% 机器人等级

print() ->
    ?P("num=~w~n", [ets:info(role_robot, size)]),
    ?P("online_num_1=~w~n", [ets:info(tab(1), size)]),
    ?P("online_num_2=~w~n", [ets:info(tab(2), size)]),
    ?P("online_num_3=~w~n", [ets:info(tab(3), size)]),
    ?P("online_num_4=~w~n", [ets:info(tab(4), size)]),
    ?P("online_num_5=~w~n", [ets:info(tab(5), size)]).

%% @doc 角色上线
-spec login(#role{}) -> ok.
login(Role = #role{id = RoleId}) ->
    sync_role(Role),
    info({del, RoleId}),
    ok.

%% @doc 角色上线
-spec logout(#role{}) -> ok | {ok, #role{}}.
logout(Role = #role{id = RoleId, lev = Lev}) ->
    info({del, RoleId}),
    case Lev >= ?role_robot_min_lev of
        true -> 
            ets:delete(tab(RoleId), RoleId),
            {ok, RoleRobot} = role_convert:do(role_robot, Role),
            ets:insert(role_robot, RoleRobot),
            info({add, RoleId});
        _ -> skip 
    end,
    ok.

%% @doc 获取战斗信息
-spec get_combat_objects(role_id(), [{pos_integer(), pos_integer()} | _]) -> {ok, list()} | false.
get_combat_objects(RoleId, PosInfo) ->
    get_combat_objects(RoleId, PosInfo, undefined).
get_combat_objects(RoleId, PosInfo, R) ->
    case get_role(RoleId, R) of
        {ok, RoleRobot = #role_robot{}} ->
            to_fight_objects(RoleRobot, PosInfo);
        _ ->
            false
    end.

%% @doc 转换镜像参战信息
to_fight_objects(Robot = #role_robot{id = RoleId, partners = PL}, PosInfo) ->
    Fun =
        fun({Pos, Id}) ->
                case lists:keyfind(Id, #partner.id, PL) of
                    P = #partner{} ->
                        Obj = partner_lib:gen_fight_object(Robot, undefined, P, combat_lib:is_leader(Pos), RoleId, ?true),
                        {true, Obj#fight_object{pos = Pos}};
                    _ -> false
                end
        end,
    {ok, lists:filtermap(Fun, PosInfo)}.

%% @doc 获取角色指定伙伴数据 ID为0表示取主伙伴
-spec get_partner(role_id(), Id::pos_integer() | list()) -> {ok, #partner{}} | false.
get_partner(RoleId, Id) ->
    get_partner(RoleId, Id, undefined).
get_partner(RoleId, Id, R) ->
    case get_role(RoleId, R) of
        {ok, #role_robot{partners = [P | _]}} when Id =:= 0 -> {ok, P};
        {ok, #role_robot{partners = PL}} when is_list(Id) ->
            {ok, [P || P <- PL, lists:member(P#partner.id, Id)]};
        {ok, RB} when is_function(Id) ->
            Id(RB);
        {ok, #role_robot{partners = PL}} ->
            case lists:keyfind(Id, #partner.id, PL) of
                P = #partner{} -> {ok, P};
                _ -> false
            end;
        _ -> false
    end.

%% 同步角色信息
-spec sync_role(#role{}) -> ok | {ok, #role_robot{}}.
sync_role(Role = #role{id = RoleId, lev = Lev, type = role}) when Lev >= ?role_robot_min_lev ->
    {ok, Robot} = role_convert:do(role_robot, Role),
    ets:insert(tab(RoleId), Robot), 
    {ok, Robot};
sync_role(_Role) -> 
    ok.

%% 获取角色机器人信息
-spec get_role(role_id()) -> {ok, #role_robot{}} | false.
get_role(RoleId) ->
    get_role(RoleId, undefined).
get_role(RoleId, Role = #role{id = RoleId}) ->
    role_convert:do(role_robot, Role);
get_role(RoleId, _) ->
    %% case catch role_query:rec(by_id, RoleId, role_robot) of
    %%     {ok, R} ->
    %%         {ok, R};
    %%     _ -> %% 是否需要判断在线再继续处理??
    cluster_lib:call(element(2, RoleId), ?MODULE, lookup, [RoleId]).
    %% end.

%% @doc 获取机器人数据
-spec lookup(role_id()) -> {ok, #role_robot{}} | false.
lookup(RoleId) ->
    case ets:lookup(tab(RoleId), RoleId) of
        [R] -> {ok, R};
        [] ->
            case ets:lookup(role_robot, RoleId) of
                [R] -> {ok, R};
                [] ->
                    case catch role_data:local_fetch(by_id, RoleId) of
                        {ok, normal, R} ->
                            ConnPid = put('@conn_pid', undefined),
                            case role_login:robot_do(R#role{type = robot}) of
                                {ok, NewR} ->
                                    put('@conn_pid', ConnPid),
                                    {ok, RoleRobot} = role_convert:do(role_robot, NewR),
                                    ets:insert(role_robot, RoleRobot),
                                    info({add, RoleId}),
                                    arena_champion_mgr:sync_role(NewR, all),
                                    ?INFO("加载机器人数据[~ts]", [NewR#role.name]),
                                    {ok, RoleRobot};
                                _ ->
                                    put('@conn_pid', ConnPid),
                                    false 
                            end;
                        _ ->
                            false
                    end;
                _ -> false
            end 
    end.

tab(1) -> role_robot_online_1;
tab(2) -> role_robot_online_2;
tab(3) -> role_robot_online_3;
tab(4) -> role_robot_online_4;
tab(5) -> role_robot_online_5;
tab({Rid,_SrvId}) -> tab(Rid);
tab(N) when N > 5 -> tab(N rem 5 + 1);
tab(_) -> tab(1).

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
    ets:new(role_robot, [set,named_table, public, {keypos, #role_robot.id}]),
    [ets:new(tab(I), [set,named_table, public, {keypos, #role_robot.id}]) || I <- lists:seq(1, 5)],
    State = #state{},
    erlang:send_after(?role_robot_loop_tick, self(), loop_check),
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info({add, RoleId}, State = #state{add_id = Id}) ->
    erase(put(RoleId, Id)),
    put(Id, {RoleId, date:unixtime()}),
    {noreply, set_deltimer(State#state{add_id = Id + 1})};

handle_info({del, RoleId}, State) ->
    case erase(erase(RoleId)) of
        {RoleId,_Time} -> ets:delete(role_robot, RoleId);
        _ -> skip
    end,
    {noreply, State};

handle_info(loop_del, State = #state{del_id = DelId}) ->
    erase(del_timer),
    case erase(DelId) of
        undefined -> skip;
        {RoleId, _Time} ->
            erase(RoleId),
            ets:delete(role_robot, RoleId)
    end,
    {noreply, set_deltimer(State#state{del_id = DelId + 1})};

%% 定时检查过期
handle_info(loop_check, State = #state{del_id = DelId, add_id = AddId}) ->
    Now = date:unixtime(),
    NewDelId = loop_check(DelId, AddId, Now),
    erlang:send_after(?role_robot_loop_tick, self(), loop_check),
    {noreply, State#state{del_id = NewDelId}};

handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    ?INFO("关闭完成:~w", [_Reason]),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%% 设置定时删除器
set_deltimer(State = #state{del_id = DelId, add_id = AddId}) when DelId + ?role_robot_cache_max < AddId ->
    case put(del_timer, ?true) of
        undefined -> erlang:send_after(11000, self(), loop_del);
        _ -> skip
    end,
    State;
set_deltimer(State) -> State.

%% 循环检查过期
loop_check(DelId, AddId, Now) ->
    case get(DelId) of
        undefined when DelId < AddId ->
            loop_check(DelId + 1, AddId, Now);
        {RoleId, Time} when Time + ?role_robot_keep_time < Now ->
            erase(DelId),
            erase(RoleId),
            ets:delete(role_robot, RoleId),
            loop_check(DelId + 1, AddId, Now);
        _ -> DelId
    end.
