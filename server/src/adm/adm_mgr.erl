%%----------------------------------------------------
% 后台相关管理进程
%% 
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(adm_mgr).
-behaviour(gen_server).
-export([
    self_charge_status/1
]).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-record(state, {}).
-include("common.hrl").
-include("role.hrl").
-include("assets.hrl").
-include("login.hrl").
-include("guild.hrl").
-include("var.hrl").

%% @doc 获取账号自充值状态
-spec self_charge_status(bitstring()) -> 0..1.
self_charge_status(Account) ->
    case ets:lookup(self_charge_account, Account) of 
        [{_, Status}] -> Status;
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
    ets:new(self_charge_account, [set, named_table, public, {keypos, 1}]),
    case db:get_all("select account from mod_self_charge where status = 1") of
        {ok, L} -> [ets:insert(self_charge_account, {Account, 1}) || [Account] <- L];
        _ -> skip 
    end,
    State = #state{},
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

%% 禁言相关处理
handle_info({banned, GMName, Remark, RoleIDs, TimeOut, _IsNotice}, State) ->
    [
        begin
            case role_query:pid(by_id, {Rid, SrvId}) of
                {ok, RPid} ->
                    role:apply(async, RPid, {fun(R) ->
                        var:set_role_var({Rid, SrvId}, other, ?var_role_ban_reason, {?T("您因触犯禁言规则而被禁言，%s后解禁"), erlang:min(TimeOut, 2051193600)}),
                        {sync, R#role{banned_time = erlang:min(TimeOut, 2051193600)}}
                                             end, []});
                _ ->
                    Sql = "update role set banned_time = ? where rid=? and srv_id=?",
                    var:set_role_var({Rid, SrvId}, other, ?var_role_ban_reason, {?T("您因触犯禁言规则而被禁言，%s后解禁"), TimeOut}),
                    db:execute(Sql, [TimeOut, Rid, SrvId])
            end,
            Type = case TimeOut =:= 0 of
                true -> <<"解除禁言"/utf8>>;
                false -> <<"禁言"/utf8>> 
            end,
            cluster_lib:cast(all, say_mgr, info, [{del_say, {Rid, SrvId}}]),
            case guild_member:gid({Rid, SrvId}) of
                {ok, {0, <<>>}} -> skip;
                {ok, Gid} ->
                    case guild_lib:info(by_id, Gid) of
                        {ok, #guild{pid = GuildPid}} -> guild:info(GuildPid, {del_say, {Rid, SrvId}});
                        _ -> skip
                    end;
                _ -> skip
            end,
            ?INFO("角色ID ~w被后台禁言，备注:~w", [{Rid, SrvId}, Remark]),
            write_log(Rid, SrvId, GMName, TimeOut, Remark, Type)
        end || {Rid, SrvId} <- RoleIDs, is_integer(Rid), is_binary(SrvId)
    ],
    {noreply, State};

%% 封号相关处理
handle_info({interdict, GMName, Remark, RoleIDs, TimeOut}, State) ->
    [
        begin
            case role_query:pid(by_id, {Rid, SrvId}) of
                {ok, RPid} ->
                    role:apply(async, RPid, {fun(R) ->
                        {sync, R#role{interdict_time = TimeOut}}
                                             end, []}),
                    role:stop(async, RPid, interdict, ?T("您的账号出现异常，请联系GM！"));
                _ ->
                    Sql = "update role set interdict_time = ? where rid=? and srv_id=?",
                    db:execute(Sql, [TimeOut, Rid, SrvId])
            end,
            Type = case TimeOut =:= 0 of
                true -> <<"解除封号"/utf8>>;
                false -> <<"封号"/utf8>>
            end,
            cluster_lib:cast(all, say_mgr, info, [{del_say, {Rid, SrvId}}]),
            catch cluster_lib:cast(all, room_bbs_mgr, info, [{del_msg, {Rid, SrvId}}]),
            partner_comment_mgr:do_cast({do_delete_by_interdict, {Rid, SrvId}}),
            case guild_member:gid({Rid, SrvId}) of
                {ok, {0, <<>>}} -> skip;
                {ok, Gid} ->
                    case guild_lib:info(by_id, Gid) of
                        {ok, #guild{pid = GuildPid}} -> guild:info(GuildPid, {del_say, {Rid, SrvId}});
                        _ -> skip
                    end;
                _ -> skip
            end,
            write_log(Rid, SrvId, GMName, TimeOut, Remark, Type)
        end || {Rid, SrvId} <- RoleIDs, is_integer(Rid), is_binary(SrvId)
    ],
    {noreply, State};

%% 设置身份标志
handle_info({set_capacity, RoleIDs, Capacity}, State) ->
    [
        case role_query:pid(by_id, {Rid, SrvId}) of
            {ok, RPid} -> 
                role:apply(async, RPid, {fun(R) ->
                                NewR = R#role{capacity = Capacity},
                                role_lib:push_base_info(NewR),
                                {sync, NewR}
                                         end, []});
            _ ->
                Sql = "update `role` set `capacity` = ? where rid = ? and srv_id = ?",
                db:execute(Sql, [Capacity, Rid, SrvId])
        end || {Rid, SrvId} <- RoleIDs, is_integer(Rid), is_binary(SrvId)
    ],
    {noreply, State};

%% 设置角色名称
handle_info({set_name, {Rid, SrvId}, NewName}, State) ->
    case role_query:pid(by_id, {Rid, SrvId}) of
        {ok, RPid} -> 
            Fun = 
            fun(R) ->
                    case role_misc:insert_name(NewName, R) of 
                        {ok, NRole} ->
                            sys_conn:pack_send(10343, {?true, <<>>, NewName}),
                            {sync, NRole};
                        _ ->
                            ok 
                    end
            end,
            role:apply(async, RPid, {Fun, []});
        _ ->
            Sql = "update `role` set `name` = ? where rid = ? and srv_id = ?",
            db:execute(Sql, [NewName, Rid, SrvId])
    end,
    {noreply, State};

handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%% 写日志
write_log(Rid, SrvId, GMName, Pasttime, Msg, TypeName) ->
    Sql = "insert into log_gm("
          "`type`, `gm_name`, `rid`, `srv_id`, `name`, "
          "`lev`, `coin`, `gold`, `logout_time`, `reason`, "
          "past_time, handle_time, channel) values("
          "?, ?, ?, ?, ?, "
          "?, ?, ?, ?, ?, "
          "?, ?, ?)",
    Now = date:unixtime(),
    case catch role_query:local_attr(by_id, {Rid, SrvId}, [#role.name, #role.lev, #role.assets, #role.login, #role.channel]) of
        {ok, [TrName, Lev, #assets{coin = Coin, gold = Gold}
            ,#login{prev_login_time = PrevLoginTime}, Channel]} ->
            case db:insert(Sql, [TypeName, GMName, Rid, SrvId, TrName
                , Lev, Coin, Gold, PrevLoginTime, Msg
                ,Pasttime, Now, Channel]) of
                {ok, _Id} -> ignore;
                _Any -> ?ERR("GM操作日志 插入失败~w",[_Any]), ignore
            end;
        _ ->
            SelectSql1 = "select `name`, `lev`, `login_time`, `channel` from `role` where `rid` = ? and `srv_id` = ?",
            case db:get_row(SelectSql1, [?i2b(Rid), SrvId]) of
                {ok, [TrName, Lev, LoginTime, Channel]}->
                    SelectSql2 = "select `coin`, `gold` from `role_assets` where `rid` = ? and `srv_id` = ?",
                    case db:get_row(SelectSql2, [?i2b(Rid), SrvId]) of
                        {ok, [Coin, Gold]} ->
                            case db:insert(Sql, [TypeName, GMName, Rid, SrvId, TrName
                                , Lev, Coin, Gold, LoginTime, Msg
                                ,Pasttime, Now, Channel]) of
                                {ok, _Id} -> ignore;
                                _Any -> ?ERR("GM操作日志 插入失败~w",[_Any]), ignore
                            end;
                        _E0_1-> ?ERR("GM操作日志 查询资产表错误~w",[_E0_1]),ignore
                    end;
                _E1->  ?ERR("GM操作日志 查询角色表报错~w", [_E1]),ignore
            end
    end.
