%%----------------------------------------------------
%% 邀请码本地管理进程
%%
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(invite_code_mgr).
-behaviour(gen_server).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-record(state, {}).
-include("common.hrl").
-include("invite_code.hrl").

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
    d_ets_lib:new_d_ets(invite_code_role, "dets/invite_code_role.dets", #invite_code_role.role_id, set),
    d_ets_lib:new_d_ets(invite_code_bind, "dets/invite_code_bind.dets", #invite_code_bind.role_id, set),
    d_ets_lib:new_d_ets(invite_code_return_bind, "dets/invite_code_return_bind.dets", #invite_code_bind.role_id, set),
    d_ets_lib:load_dets_to_ets(invite_code_role, fun(D)-> role_ver(D) end),
    d_ets_lib:load_dets_to_ets(invite_code_bind, fun(D)-> bind_role_ver(D) end),
    d_ets_lib:load_dets_to_ets(invite_code_return_bind, fun(D)-> bind_role_ver(D) end),
    State = #state{},
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

handle_call(_Request, _From, State) ->
    {noreply, State}.

%% 绑定角色信息
handle_cast({bind, BindRole = #invite_code_bind{bind_id = BindId, role_id = RoleId}}, State) ->
    Max = ?invite_code_bind_num,
    case ets:lookup(invite_code_role, BindId) of 
        [R = #invite_code_role{num = Num, list = List}] when Num < Max ->
            case lists:member(RoleId, List) of 
                true -> pass;
                _ ->
                    case sys_lib:is_local(BindId) of 
                        true -> skip;
                        _ ->
                            case ets:lookup(invite_code_bind, BindId) of
                                [BRole] -> 
                                    big_world_lib:cast(element(2, RoleId), ets, insert, [invite_code_bind, BRole]);
                                _ -> ?ERR("查找不到被绑定角色信息:~w", [BindId])
                            end 
                    end,
                    role_lib:cast(by_id, BindId, {invite_code, apply_add_bind_role, [BindRole]}),
                    role_lib:cast(by_id, RoleId, {invite_code, push_bind_role, []}),
                    role:pack_send(RoleId, 19801, {?true, <<>>}),
                    NewR = R#invite_code_role{num = Num + 1, list = [RoleId | List]},
                    d_ets_lib:save_d_ets(invite_code_role, NewR),
                    d_ets_lib:save_d_ets(invite_code_bind, BindRole)
            end;
        _Info -> 
            _Ret = big_world_lib:cast(element(2, RoleId), d_ets_lib, clear_d_ets, [invite_code_bind, RoleId]),
            role_lib:cast(by_id, RoleId, {invite_code, apply_bind_fail, [BindId]}),
            ?ERR("绑定失败:~w ret: ~w", [_Info, _Ret])
    end,
    {noreply, State};

%% 绑定角色信息
handle_cast({bind_return, BindRole = #invite_code_bind{bind_id = BindId, role_id = RoleId}}, State) ->
    Max = ?invite_code_bind_num,
    case ets:lookup(invite_code_role, BindId) of
        [R = #invite_code_role{return_num = Num, return_list = List}] when Num < Max ->
            case lists:member(RoleId, List) of
                true -> pass;
                _ ->
                    case sys_lib:is_local(BindId) of
                        true -> skip;
                        _ ->
                            case ets:lookup(invite_code_return_bind, BindId) of
                                [BRole] ->
                                    big_world_lib:cast(element(2, RoleId), ets, insert, [invite_code_return_bind, BRole]);
                                _ -> ?ERR("查找不到被绑定角色信息:~w", [BindId])
                            end
                    end,
                    role_lib:cast(by_id, BindId, {invite_code_return, apply_add_bind_role, [BindRole]}),
                    NewR = R#invite_code_role{return_num = Num + 1, return_list = [RoleId | List]},
                    d_ets_lib:save_d_ets(invite_code_role, NewR),
                    d_ets_lib:save_d_ets(invite_code_return_bind, BindRole)
            end;
        _Info ->
            _Ret = big_world_lib:cast(element(2, RoleId), d_ets_lib, clear_d_ets, [invite_code_return_bind, RoleId]),
            role_lib:cast(by_id, RoleId, {invite_code_return, apply_bind_fail, [BindId]}),
            ?ERR("绑定失败:~w ret: ~w", [_Info, _Ret])
    end,
    {noreply, State};

handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    d_ets_lib:save(invite_code_role),
    d_ets_lib:save(invite_code_bind),
    ?INFO("关闭完成"),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

role_ver({invite_code_role, RoleId, Code, Time, Num, List}) ->
    ReturnNum = 0,
    ReturnList = [],
    role_ver({invite_code_role, RoleId, Code, Time, Num, List, ReturnNum, ReturnList});
role_ver(D) ->
    {ok, D}.

bind_role_ver({invite_code_bind, RoleId, BindId, Account, Name, Sex, Lev, Vip, Power, Face, AvatarBid, Online, LoginTIme, Code, Time}) ->
    RegIdfa = <<>>,
    bind_role_ver({invite_code_bind, RoleId, BindId, Account, Name, Sex, Lev, Vip, Power, Face, AvatarBid, Online, LoginTIme, Code, Time, RegIdfa});
bind_role_ver({invite_code_bind, RoleId, BindId, Account, Name, Sex, Lev, Vip, Power, Face, AvatarBid, Online, LoginTIme, Code, Time, RegIdfa}) ->
    RegIp = <<>>,
    bind_role_ver({invite_code_bind, RoleId, BindId, Account, Name, Sex, Lev, Vip, Power, Face, AvatarBid, Online, LoginTIme, Code, Time, RegIdfa, RegIp});
bind_role_ver({invite_code_bind, RoleId, BindId, Account, Name, Sex, Lev, Vip, Power, Face, AvatarBid, Online, LoginTIme, Code, Time, RegIdfa, RegIp}) ->
    IsReturn = 0,
    ReturnCharge = 0,
    ReturnPower = 0,
    bind_role_ver({invite_code_bind, RoleId, BindId, Account, Name, Sex, Lev, Vip, Power, Face, AvatarBid, Online, LoginTIme, Code, Time, RegIdfa, RegIp, IsReturn, ReturnCharge, ReturnPower});
bind_role_ver({invite_code_bind, RoleId, BindId, Account, Name, Sex, Lev, Vip, Power, Face, AvatarBid, Online, LoginTIme, Code, Time, RegIdfa, RegIp, IsReturn, ReturnCharge, ReturnPower}) ->
    FaceUpdateTime = 0,
    FaceFile = <<>>,
    bind_role_ver({invite_code_bind, RoleId, BindId, Account, Name, Sex, Lev, Vip, Power, Face, AvatarBid, Online, LoginTIme, Code, Time, RegIdfa, RegIp, IsReturn, ReturnCharge, ReturnPower, FaceUpdateTime, FaceFile});
bind_role_ver(D) ->
    {ok, D#invite_code_bind{online = ?false}}.
