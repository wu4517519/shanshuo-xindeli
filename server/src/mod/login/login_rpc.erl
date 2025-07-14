%% ---------------------------------------
%% 登录命令处理（由于尚未登录，本模块由conn进程处理
%% @author cayleung@gmail.com
%% @end
%% ---------------------------------------
-module(login_rpc).
-export([handle/3, get_srv_id/0, update_login_args/3, update_ip/1, acc_group/1]).
%-define(debug, 1).
-include("common.hrl").
-include("conn.hrl").
-include("link.hrl").
-include("role.hrl").
-include("role_misc.hrl").
-include("var.hrl").
-include("role_query.hrl").
-define(MAX_ROLE_NUM, 1).   %% 可创建角色的数量上限

update_ip(all) ->
    role_group:apply(world, {?MODULE, update_ip, []});
update_ip(#role{link = #link{ip = IP}}) ->
    {ProvinceName, CityName} = ip_mgr:ip_to_address(IP),
    put(province_name, ProvinceName),
    put(city_name, CityName),
    ok.

%% @doc 获取渠道号返回账号分组 
acc_group(<<"tanwan", _/binary>>) -> <<"50">>;
acc_group(<<"bingniao", _/binary>>) -> <<"51">>;
acc_group(<<"6kw", _/binary>>) -> <<"52">>;
acc_group(<<"9377", _/binary>>) -> <<"53">>;
acc_group(<<"ssgc_", _/binary>>) -> <<"53">>;
acc_group(<<"test", _/binary>>) -> <<"0">>;
acc_group(<<"demo", _/binary>>) -> <<"0">>;
acc_group(<<"release", _/binary>>) -> <<"0">>;
acc_group(<<"16_", _/binary>>) -> <<"1">>;
acc_group(<<"47_", _/binary>>) -> <<"1">>;
acc_group(<<"sy_win", _/binary>>) -> <<"1">>;
acc_group(<<"syios_djsdmm", _/binary>>) -> <<"6">>;
acc_group(<<"syios", _/binary>>) -> <<"3">>;
acc_group(<<"66_", _/binary>>) -> <<"7">>;
acc_group(_) -> <<"2">>.

%% 创建角色（必须帐号登录成功
handle(10101, _Data, #conn{pid_object = ObjectPid}) when ObjectPid =/= undefined ->
    ok;
handle(10101, {_Sex, _Name, _Career, Channel}, #conn{account = Account, ip = Ip}) when Account /= <<>> ->
    Career = ?career_normal,
    Sex = ?sex_unknown,
    Flag = check_channel_create(Channel),
    IDFA = get('idfa'),
    IpBin = util:ip_to_binary(Ip),
    GetuiCid = get('getui_cid'),
    case auth_info([{idfa, IDFA}, {ip, IpBin}, {getui_cid, GetuiCid}]) of 
        {false, Reason} ->
            {stop, {2, Reason, 0, <<>>, <<>>, 0}};
        _ ->
            AccGroup = acc_group(Channel),
            case db:get_one("SELECT COUNT(*) FROM role WHERE account = binary ? and acc_group = ?", [Account, AccGroup]) of
                _ when Flag =:= false -> {stop, {2, ?T("该包不能在该区创建号"), 0, <<>>, <<>>, 0}};
                {error, _} -> {stop, {2, ?T("获取账号信息失败"), 0, <<>>, <<>>, 0}};
                {ok, Num} when Num >= ?MAX_ROLE_NUM -> {stop, {2, ?T("已到达创建上限，无法创建角色"), 0, <<>>, <<>>, 0}};
                {ok, _Num} ->
                    Rid = sys_env:update_counter(role_max_rid, 1),
                    Name2 = role_misc:rand_name(Rid),
                    Now = date:unixtime(),
                    SrvId = get_srv_id(),

                    DeviceId = get('device_id'),
                    Sql =
                    "insert into role("
                    "rid, srv_id, account, name, sex, career "
                    ", lev, reg_time, login_time, logout_time "
                    ", reg_ip, login_ip, is_online, getui_cid, device_type, os_ver, carrier_name, net_type"
                    ", reg_channel, reg_device_id, reg_idfa, reg_os_name, reg_app_name, reg_package_name, reg_package_version"
                    ", channel, device_id, idfa, os_name, app_name, package_name, package_version, acc_group"
                    ") values ("
                    "?, ?, ?, ?, ?, ?"
                    ", ?, ?, ?, ?"
                    ", ?, ?, ?, ?, ?, ?, ?, ?"
                    ", ?, ?, ?, ?, ?, ?, ?"
                    ", ?, ?, ?, ?, ?, ?, ?, ?"
                    ")",
                    Agrs = [
                            Rid, SrvId, Account, Name2, Sex, Career
                            , 1, Now, 0, 0
                            , IpBin, IpBin, 0, GetuiCid, get(device_type), get(os_ver), get(carrier_name), get(net_type)
                            , Channel, DeviceId, IDFA, get(os_name), get(app_name), get(package_name), get(package_version)
                            , Channel, DeviceId, IDFA, get(os_name), get(app_name), get(package_name), get(package_version), AccGroup
                           ],
                    case db:insert(Sql, Agrs) of
                        {error, _} ->
                            ?ERR("创建角色失败:~w", [Agrs]),
                            server_monitor:error(?error_create),
                            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("建号失败"), ?LS("建号失败，需马上上线查看处理")),
                            {stop, {2, ?T("创建角色失败"), 0, <<>>, <<>>, 0}};
                        {ok, Rid} ->
                            put('role_ids', [{Rid, SrvId} | get('role_ids')]),
                            ip_mgr:inc_reg_idfa(IDFA),
                            ip_mgr:inc_reg_ip(IpBin),
                            ip_mgr:inc_reg_getui_cid(GetuiCid),
                            {reply, {?true, <<>>, Rid, SrvId, Name2, Now}}    %% 创建角色成功
                    end
            end 
    end;

%% 登录角色（必须帐号登录成功
handle(10102, _Data, #conn{pid_object = ObjectPid}) when ObjectPid =/= undefined ->
    ok;
handle(10102, {Rid, SrvId}, Conn = #conn{account = Account, ip = Ip, socket = Socket, port = Port, conn_pid = ConnPid})
    when Account /= <<>> ->
    Id = {Rid, SrvId},
    Link = #link{
          socket = Socket
        , conn_pid = ConnPid
        , ip = Ip
        , port = Port
    },
    case check_login(Id, Account, sys_env:get(platform), Ip) of
        {error, Reason} ->
            {stop, {0, Reason, date:unixtime(), world_lev:get_world_lev()}};
        {error, ErrCode, Reason} ->
            {stop, {ErrCode, Reason, date:unixtime(), world_lev:get_world_lev()}};
        {ok} ->
            case role_query:local_pid(by_id, Id) of
                {ok, Pid} -> %% 角色已经在线，且属于当前帐号
                    %%?INFO("login:~s pid:~w", [Account, self()]),
                    role_switch(Pid, Link, Conn, {Rid, SrvId});
                {error, busy} ->             %% 进程还在运行中
                    %%?INFO("login:~s pid:~w", [Account, self()]),
                    {reply, {0, ?T("登录失败，请再尝试一次，如果还是失败，请联系GM"), date:unixtime(), world_lev:get_world_lev()}};
                {error, bad_process} ->             %% 程序异常退出了
                    {reply, {0, ?T("登录失败，您的数据出现异常，请再尝试一次，如果还是失败，请联系GM"), date:unixtime(), world_lev:get_world_lev()}};
                {error, not_found} -> %% 角色不在线
                    role_login(Id, Link, Conn);
                _O ->   %% 异常命令
                    %%?INFO("login:~s pid:~w", [Account, self()]),
                    ?ERR("登陆出错,Reason ~w", [_O]),
                    {reply, {0, ?T("登录失败"), date:unixtime(), world_lev:get_world_lev()}}
            end
    end;

%% 角色重新连接（必须帐号登录成功
handle(10103, _Data, #conn{pid_object = ObjectPid}) when ObjectPid =/= undefined ->
    ok;
handle(10103, {Rid, SrvId}, Conn = #conn{account = Account, ip = Ip, socket = Socket, port = Port, conn_pid = ConnPid})
    when Account /= <<>> ->
    Id = {Rid, SrvId},
    Link = #link{
          socket = Socket
        , conn_pid = ConnPid
        , ip = Ip
        , port = Port
    },
    case check_login(Id, Account, sys_env:get(platform), Ip) of
        {error, Reason} ->
            {stop, {0, Reason, date:unixtime(), world_lev:get_world_lev()}};
        {error, ErrCode, Reason} ->
            {stop, {ErrCode, Reason, date:unixtime(), world_lev:get_world_lev()}};
        {ok} ->
            case role_query:local_pid(by_id, Id) of
                {ok, Pid} -> %% 角色已经在线，且属于当前帐号
                    role_reconnect(Pid, Link, Conn, {Rid, SrvId});
                {error, busy} ->             %% 进程还在运行中
                    %%?INFO("login:~s pid:~w", [Account, self()]),
                    {stop, {0, ?T("登录失败，请再尝试一次，如果还是失败，请联系GM"), date:unixtime(), world_lev:get_world_lev()}};
                {error, bad_process} ->             %% 程序异常退出了
                    {stop, {0, ?T("登录失败，您的数据出现异常，请再尝试一次，如果还是失败，请联系GM"), date:unixtime(), world_lev:get_world_lev()}};
                {error, not_found} -> %% 角色不在线
                    role_login(Id, Link, Conn);
                    %% {stop, {2, ?T("登录失败"), date:unixtime(), world_lev:get_world_lev()}};
                _O ->   %% 异常命令
                    ?INFO("login:~s pid:~w", [Account, self()]),
                    {stop, {0, ?T("登录失败"), date:unixtime(), world_lev:get_world_lev()}}
            end
    end;

handle(_Cmd, _Data, _Conn = #conn{account = _Account}) ->
    ?DEBUG("_Conn ~w", [_Conn]),
    ?DEBUG("{_Cmd, _Data, Account} ~w", [{_Cmd, _Data, _Account}]),
    {error, unknown_cmd}.

%% 判断能否登录
check_login(Id, Account, Platform, IP) ->
    case lists:member(Id, get('role_ids')) of
        false ->
            ?ERR("~s====Id:~w role_ids:~w", [Account, Id, get(role_ids)]),
            {error, 2, ?T("登录失败,角色id不存在")};
        true ->
            conn_login_rpc:check_can_login(Account, Platform, IP)
    end.

%% 获取srv_id
get_srv_id() ->
    case get('enter_srv_id') of
        SrvId when SrvId =/= <<>> ->
            case sys_lib:is_local(SrvId) of
                true -> SrvId;
                false ->
                    ?ERR("客户端传过来的enter_srv_id不是本服的srv_id, enter_srv_id ~s", [SrvId]),
                    sys_lib:srv_id()
            end;
        _ -> sys_lib:srv_id()
    end.

%% 获取登录信息
login_args() ->
    [{device_id, get(device_id)}, {getui_cid, get(getui_cid)}, {idfa, get(idfa)}, {channel, get(channel)}, {device_type, get(device_type)}, {os_name, get(os_name)}, {app_name, get(app_name)}, {package_name, get(package_name)}, {package_version, get(package_version)}, {os_ver, get(os_ver)}, {carrier_name, get(carrier_name)}, {net_type, get(net_type)}, {resolution, get(resolution)},{now_ver,get(now_ver)}, {srv_lock_ver, get(srv_lock_ver)}, {emulator, get(emulator)}, {login_auth_fail, get(login_auth_fail)}].

%% 更新登录信息
update_login_args(Role, Args, Flag) ->
    NRole = Role#role{
      device_id = find_not_null(device_id, Args, Role#role.device_id),
      getui_cid = find_not_null(getui_cid, Args, Role#role.getui_cid),
      device_type = find_not_null(device_type, Args, Role#role.device_type),
      idfa = find_not_null(idfa, Args, Role#role.idfa),
      channel = find_not_null(channel, Args, Role#role.channel),
      os_name = find_not_null(os_name, Args, Role#role.os_name),
      app_name = find_not_null(app_name, Args, Role#role.app_name),
      package_name = find_not_null(package_name, Args, Role#role.package_name),
      package_ver = find_not_null(package_version, Args, Role#role.package_ver),
      os_ver = find_not_null(os_ver, Args, Role#role.os_ver),
      carrier_name = find_not_null(carrier_name, Args, Role#role.carrier_name),
      net_type = find_not_null(net_type, Args, Role#role.net_type),
      resolution = find_not_null(resolution, Args, Role#role.resolution)
     },
    put(now_ver, find_not_null(now_ver, Args, <<>>)),
    put(srv_lock_ver, find_not_null(srv_lock_ver, Args, <<>>)),
    put(emulator, find_not_null(emulator, Args, <<>>)),
    put(login_auth_fail, find_not_null(login_auth_fail, Args, undefined)),
    getui_mgr:sync_cache(NRole),
    case Flag of 
        true -> role_num_online:switch_channel_online(Role#role.channel, NRole#role.channel);
        _ -> skip 
    end,
    Now = date:unixtime(),
    NRole1 =
    case get(emulator) of
        <<"true">> ->
            case var:get_var(NRole, other, ?var_other_emulator_guild_flag, 0) of
                OverTime when OverTime > Now ->
                    NRole;
                _ ->
                    var:set_var(NRole, other, ?var_other_emulator_guild_flag, Now + ?day_s(7))
            end;
        _ ->
            NRole
    end,
    NRole1.
find_not_null(Key, L, DefVal) ->
    case lists:keyfind(Key, 1, L) of
        {Key, Val} when Val =/= <<>> -> Val;
        _ -> DefVal
    end.

register_conn(Conn = #conn{account = Account, ip = {P1, P2, P3, P4}, port = Port}) ->
    erlang:register(list_to_atom(binary_to_list(unicode:characters_to_binary(lists:concat(["conn_", ?b2l(Account), "_", P1, "_", P2, "_", P3, "_", P4, "_", Port])))), self()), %% 注册一个名字，方便查看进程状态
    Conn.

%% 角色登录
role_login({Rid, SrvId}, Link, Conn = #conn{account = Account, ip = IP}) ->
    {ProvinceName, CityName} = ip_mgr:ip_to_address(IP),
    Args = [{province_name, ProvinceName}, {city_name, CityName} | login_args()],
    case role:start(Rid, SrvId, Account, Link, Args) of
        {ok, Pid} ->
%%             ?INFO("login:~s pid:~w", [Account, self()]),
            register_conn(Conn),
            {reply, {1, <<>>, date:unixtime(), world_lev:get_world_lev()}, Conn#conn{object = role, pid_object = Pid}};    %% 更换为角色进程处理
        {error, {data_lock, Time}} ->
            ?INFO("角色数据被锁定,不能登陆~w:~s", [Rid, SrvId]),
            Min = Time div ?minu_s,
            Sev = Time rem ?minu_s,
            {stop, {0, util:format_ex(?T("警告：您的城堡正在遭受攻击！请稍等，稍后您才能回到您的城堡！预计等待时间：~w分钟~w秒"),[Min, Sev]), date:unixtime(), world_lev:get_world_lev()}};
        {error, {already_started, _}} ->
        %% {error, already_online} ->
            ?ERR("角色已在线~w:~s", [Rid, SrvId]),
            %%  ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("登录异常"), ?LS("角色已在线，需马上上线查看处理")),
            {reply, {0, ?T("角色已在线上，登录失败"), date:unixtime(), world_lev:get_world_lev()}};
        {error, load_failure} ->
            ?ERR("登录失败~w:~s", [Rid, SrvId]),
            {reply, {0, ?T("加载角色数据时发生异常"), date:unixtime(), world_lev:get_world_lev()}};
        {error, interdict} -> %% 被封号
            %%?INFO("login:~s pid:~w", [Account, self()]),
            {stop, {0, ?T("亲，您的账号可能有异常，请联系GM哦~"), date:unixtime(), world_lev:get_world_lev()}};
        {error, bad_account} ->
            ?ERR("角色数据[~w:~s]，和当前帐号不一致[~s]", [Rid, SrvId, Account]),
            {stop, {0, ?T("当前帐号异常"), date:unixtime(), world_lev:get_world_lev()}};
        {error, black_ip} ->
            %%?INFO("login:~s pid:~w", [Account, self()]),
            {stop, {0, ?T("您的账号已经被封，请联系GM!!!"), date:unixtime(), world_lev:get_world_lev()}};
        {error, _Reason} ->
            ?ERR("登录失败~w:~s Reason:~w", [Rid, SrvId, _Reason]),
            {reply, {0, ?T("加载角色数据时发生异常"), date:unixtime(), world_lev:get_world_lev()}}
    end.

%% 接管角色
role_switch(Pid, Link, Conn, RoleId) ->
    Args = login_args(),
    case catch role:apply(sync, Pid, {fun apply_role_switch/3, [Link, Args]}) of
        ok ->
            register_conn(Conn),
            {reply, {?true, <<>>, date:unixtime(), world_lev:get_world_lev()}, Conn#conn{object = role, pid_object = Pid}};
        {false, Reason} ->
            {stop, {?false, Reason, date:unixtime(), world_lev:get_world_lev()}};
        {error, Reason} ->
            ?ERR("角色重登陆失败! Reason ~w", [Reason]),
            {stop, {?false, ?T("数据过期,请重新登录!"), date:unixtime(), world_lev:get_world_lev()}};
        _Reason ->
            acc_login_err(RoleId, Pid, ?LS("登录失败"), ?LS("角色登陆失败")),
            ?ERR("角色重登陆失败1！[_Reason ~w]", [_Reason]),
            {stop, {?false, ?T("重连失败1"), date:unixtime(), world_lev:get_world_lev()}}
    end.

%% 顶号处理
apply_role_switch(Role = #role{link = #link{conn_pid = OldConnPid, ip = _IP}, misc = Misc, interdict_time = InterdictTime}, Link = #link{conn_pid = ConnPid, ip = _NewIP}, Args) ->
    Now = date:unixtime(),
    Channel =  list_util:keyfind(channel, Args, <<>>),
    case InterdictTime > Now andalso Channel =/= <<"release2">> andalso Channel =/= <<"demo">> of
        true ->
            {ok, {false, ?T("您的账号已经被封，请联系GM!!!")}};
        _ ->
            ?DEBUG("角色[~ts]切换账号==~w", [Role#role.name, ConnPid]),
            erlang:unlink(OldConnPid),
            erlang:link(ConnPid),
            put('@conn_pid', ConnPid),          %% 缓存连接器进程，以供缓冲区发送时直接调用
            role:put_dict('@login_type', role_switch),
            combat:quit_watch_combat(Role),
            Role1 = combat_replay_server:disconnect(Role),
            Role2 = update_login_args(Role1#role{is_online = 1, link = Link, is_ready = 0, combat_pid = 0, misc = Misc#role_misc{combat_watch_pid = 0}}, Args, true),
            util:unset_timer('delay_stop'),
            role_query:sync_cache(Role2),
            role_query:sync_index(Role2),
            spawn(
              fun() ->
                      sys_conn:pack_send(OldConnPid, 10310, {1, ?T("当前角色已经在别处登录，你被迫下线。")}),
                      util:sleep(500),
                      erlang:exit(OldConnPid, kill) %% 强制关闭之前的连接器
              end
             ),
            role_group:join(all, Role2),
            {ok, NRole} = combat_loop:enter(Role2, 0),
            {ok, ok, NRole} 
    end.
%% 角色重连
role_reconnect(Pid, Link, Conn, RoleId) ->
    Args = login_args(),
    case catch role:apply(sync, Pid, {fun apply_role_reconnect/3, [Link, Args]}) of
        ok ->
            {reply, {?true, <<>>, date:unixtime(), world_lev:get_world_lev()}, Conn#conn{object = role, pid_object = Pid}};
        {error, Reason} ->
            ?ERR("角色重连失败! Reason ~w", [Reason]),
            {stop, {?false, ?T("数据过期,请重新登录!"), date:unixtime(), world_lev:get_world_lev()}};
        _Reason ->
            acc_login_err(RoleId, Pid, ?LS("重连失败"), ?LS("角色重连失败")),
            ?ERR("角色重连失败1！[_Reason ~w]", [_Reason]),
            {stop, {?false, ?T("重连失败1"), date:unixtime(), world_lev:get_world_lev()}}
    end.
apply_role_reconnect(Role = #role{link = #link{conn_pid = OldConnPid, ip = _IP}}, Link = #link{conn_pid = ConnPid, ip = _NewIP}, Args) ->
    ?DEBUG("角色[~ts]断线重连:~w", [Role#role.name, ConnPid]),
    erlang:unlink(OldConnPid),
    erlang:link(ConnPid),
    put('@conn_pid', ConnPid),          %% 缓存连接器进程，以供缓冲区发送时直接调用
    role:put_dict('@login_type', reconnect),
    Role2 = update_login_args(Role#role{is_online = 1, link = Link, is_ready = 0}, Args, true),
    util:unset_timer('delay_stop'),
    role_query:sync_cache(Role2),
    role_query:sync_index(Role2),
    spawn(
        fun() ->
                sys_conn:pack_send(OldConnPid, 10310, {1, ?T("当前角色已经在别处登录，你被迫下线。")}),
                util:sleep(500),
                erlang:exit(OldConnPid, kill) %% 强制关闭之前的连接器
        end
    ),
    role_group:join(all, Role2),
    {ok, ok, Role2}.

acc_login_err(RoleId, RolePid, Type, Msg) ->
    case catch ets:update_counter(role_id_index, RoleId, {#id_index.login_err, 1}) of
        3 -> 
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, Type, Msg),
            catch ?ERR("error==>>~w", [recon:info(RolePid)]);
        _ -> skip 
    end.

%% 判断这个渠道包是否能创建号
check_channel_create(<<"release">>) -> %% 稳定服渠道
    P = sys_env:get(platform),
    lists:member(P, ["release", "local", "demo", "dev"]);
check_channel_create(_) -> true.

%% 检查设备信息
auth_info(_) -> true;
auth_info(L) ->
    case check_icebird(get(icebird_args)) of 
        true ->
            WhiteIp = get(white_ip),
            case sys_env:get(platform) of 
                "verifyios" -> true;
                "release2" -> true;
                "dev" -> true;
                "local" -> true;
                "mix" -> true;
                _ when WhiteIp =:= true -> true;
                _ -> do_auth_info(L)
            end;
        Ret -> Ret
    end.
do_auth_info([]) -> true;
do_auth_info([{idfa, <<"mac">>} | _]) -> true;
do_auth_info([{idfa, <<"robot">>} | _]) -> true;
do_auth_info([{idfa, <<"windows">>} | _]) -> true;
do_auth_info([{idfa, <<"error">>} | T]) -> 
    do_auth_info(T);
do_auth_info([{idfa, Idfa} | T]) ->
    IsEmulator = get(emulator),
    Channel = get(channel),
    Max = case ip_mgr:device_black_type(Idfa) of 
              _ when IsEmulator =:= <<"true">> -> 1;
              _ when Channel =:= <<"16_20">> -> 1;
              _ when Channel =:= <<"syios_djsdmm">> -> 1;
              1 -> 1;
              2 -> 2;
              _ -> 3 
          end,
    case ip_mgr:reg_idfa(Idfa) < Max of
        true -> do_auth_info(T);
        false ->
            ?ERR("设备号申请创建角色数量达上限:~s", [Idfa]),
            {false, ?T("该包不能在该区创建号")} 
    end;
do_auth_info([{ip, Ip} | T]) ->
    Max = case get(channel) of 
        <<"16_20">> -> 3;
        <<"syios_djsdmm">> -> 1;
        _ -> 10 
    end,
    case ip_mgr:reg_ip(Ip) < Max of
        true -> do_auth_info(T);
        false ->
            ?ERR("IP申请创建角色数量达上限:~s php_ip:~s", [Ip, get(cli_ip)]),
            {false, ?T("该包不能在该区创建号2")} 
    end;
do_auth_info([{getui_cid, <<>>} | T]) ->
    do_auth_info(T);
do_auth_info([{getui_cid, Cid} | T]) ->
    case ip_mgr:reg_getui_cid(Cid) < 6 of
        true -> do_auth_info(T);
        false ->
            ?ERR("getui_cid申请创建角色数量达上限:~s", [Cid]),
            {false, ?T("该包不能在该区创建号3")} 
    end.

check_icebird(_) -> true.
