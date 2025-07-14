%% ---------------------------------------
%% 角色命令相关处理
%% @author cayleung@gmail.com
%% @end
%% ---------------------------------------
-module(role_rpc).
-export([
    handle/3
]).
-include("common.hrl").
-include("role.hrl").
-include("role_online.hrl").
-include("pos.hrl").
-include("link.hrl").
-include("charge.hrl").
-include("trigger.hrl").
-include("var.hrl").

%% 客户端完成基础资源加载
handle(10300, {}, Role = #role{id = {Rid, SrvId}, name = Name, pid = RPid, is_ready = IsReady, pos = Pos}) ->
    %% 重连的时候,也需要跑ready的流程(否则有些状态不同步,因为断线的时候,角色可能在被队伍带差操作)
    case IsReady of
        ?true ->
            ok;
        _ ->
            %% sys_conn:set_group(ConnPid, loading_role, role),  %% 升级连接进程的命令权限
            Role2 = Role#role{is_ready = ?true},
            ?DEBUG("角色[~w, ~s], name:~ts, account ~ts, 进入游戏", [Rid, SrvId,Name, Role#role.account]),
            case catch role_listener:ready(Role2) of
                {ok, Role3} when is_record(Role3, role) ->
                    Role4 = role_logout:set_online(Role3),
                    ?DEBUG("角色[~w, ~s], name:~ts, account ~ts, 进入游戏成功", [Rid, SrvId,Name, Role#role.account]),
                    {sync, Role4};
                _Reason ->
                    ?ERR("id: {~w, ~s} [~ts]的角色进程处理命令时出错:~w", [Rid, SrvId, Name, _Reason]),
                    role:stop(async, RPid, ?T("登入异常")),
                    server_monitor:error(?error_ready),
                    {ok}
            end
    end;

%% 角色基本信息
handle(10301, {}, Role = #role{}) ->
    role_lib:push_base_info(Role),
    {ok};

%% 资产数据
handle(10302, {}, Role = #role{}) ->
    role_lib:push_assets(Role),
    {ok};

%% 设置个性签名
handle(10309, {Signature}, #role{signature = OldSignature}) when byte_size(Signature) > 210 ->
    {reply, {?false, ?T("内容长度非法"), OldSignature}};
handle(10309, {Signature}, Role = #role{signature = OldSignature}) ->
    case keyword:check(base, Signature) of
        true ->
            {reply, {?true, ?T("修改成功"), Signature}, Role#role{signature = Signature}};
        _ ->
            {reply, {?false, ?T("内容违法"), OldSignature}}
    end;

%% 强制下线
handle(10312, {}, #role{}) ->
    util:set_timer('delay_kick_out', 1, {stop, normal, ?T("请重新登录")}),
    {ok};

%% 查看角色信息
handle(10315, {Rid, SrvId}, Role) ->
    role_view:find(Role, {Rid, SrvId}, base_info),
    ok;

%% 膜拜
handle(10316, {Type, Rid, SrvId, Idx}, Role) ->
    case role_misc:worship(Role, Type, {Rid, SrvId}) of 
        {ok, NRole} ->
            {reply, {?true, <<>>, Type, Rid, SrvId, Idx}, NRole};
        {false, Reason} ->
            {reply, {?false, Reason, Type, Rid, SrvId, Idx}}
    end;

%% 初膜拜次数
handle(10317, {}, Role) ->
    role_misc:push_worship(Role),
    ok;

%% 设置自动PK
handle(10318, {AutoPK}, Role) ->
    NRole = var:set_var(Role, other, ?var_other_auto_pk, AutoPK),
    role_robot:sync_role(NRole),
    {reply, {?true, ?T("设置成功"), AutoPK}, NRole};

%% 初膜拜次数
handle(10319, {}, Role) ->
    role_misc:push_cluster_worship(Role),
    ok;

%% 巅峰冠军赛被膜拜次数
handle(10320, {}, Role) ->
    role_misc:push_peak_worship(Role),
    ok;

%% 系统设置
handle(10322, {Code}, Role = #role{}) ->
    {ok, Role1, NewGameSet} = role_misc:set_game_set(Role, Code),
    {reply, {NewGameSet}, Role1};

%% 获取系统设置
handle(10323, {}, Role = #role{}) ->
    Code = role_misc:get_game_set(Role),
    {reply, {Code}};

%% 头像列表
handle(10325, {}, Role = #role{}) ->
    FaceList = role_face:get_face(Role),
    {reply, {FaceList}};

%% 角色设置头像
handle(10327, {FaceId}, Role = #role{}) ->
    case role_face:set_face(Role, FaceId) of
        {ok, NRole} ->
            primus:sync_role(NRole),
            {reply, {?true, <<>>, FaceId}, NRole};
        {error, Msg} ->
            {reply, {?false, Msg, 0}}
    end;

%% 空间背景列表
handle(10328, {}, Role = #role{}) ->
    BackdropList = role_misc:get_backdrop(Role),
    {reply, {BackdropList}};

%% 角色设置空间背景
handle(10329, {BackdropId}, Role = #role{}) ->
    case role_misc:set_backdrop(Role, BackdropId) of
        {ok, NRole} ->
            {reply, {?true, <<>>, BackdropId}, NRole};
        {error, Msg} ->
            {reply, {?false, Msg, 0}}
    end;

%% 请求上传头像参数，开始上传头像
handle(10330, {}, Role) ->
    case role_face:upload_start(Role) of 
        {ok, Data, NRole} ->
            {reply, Data, NRole};
        _ ->
            ok 
    end;

%% 通知上传成功
handle(10332, {}, Role) ->
    case role_misc:check_cd(cd_rpc_10332, 30000) of
        true ->
            case role_face:upload_finish(Role) of
                {ok, {FaceFile, UpdateTime}, NRole} ->
                    {reply, {?true, ?T("上传成功"), FaceFile, UpdateTime}, NRole};
                {false, Msg} ->
                    {reply, {?false, Msg, <<>>, 0}}
            end;
        _ ->
            {reply, {?false, ?T("操作过频繁"), <<>>, 0}}
    end;

%% 使用自定义头像
handle(10333, {}, Role) ->
    case role_face:upload_use(Role) of
        {ok, {FaceFile, UpdateTime}, NRole} ->
            {reply, {?true, ?T("使用成功"), FaceFile, UpdateTime}, NRole};
        {false, Msg} ->
            {reply, {?false, Msg, <<>>, 0}}
    end;

%% 角色改名
handle(10343, {Name, Sex}, Role) when Sex =:= ?sex_male orelse Sex =:= ?sex_female ->
    role:send_buff_begin(),
    case role_misc:rename(Role, Name, Sex) of
        {ok, NRole} ->
            role:send_buff_flush(),
            FirstRename = role_lib:if_first_name(NRole),
            {reply, {?true, <<>>, Name, Sex, FirstRename}, NRole};
        {error, Msg} ->
            role:send_buff_clean(),
            FirstRename = role_lib:if_first_name(Role),
            {reply, {?false, Msg, Role#role.name, Role#role.sex, FirstRename}}
    end;

handle(10343, {_Name, _Sex}, Role) ->
    FirstRename = role_lib:if_first_name(Role),
    {reply, {?false, ?T("性别设置有误"), Role#role.name, Role#role.sex, FirstRename}};

%% 推送当前外观信息
handle(10345, {}, Role) ->
    role_looks:push_info(Role),
    ok;

%% @doc 外观使用
handle(10346, {Id}, Role) ->
    case role_looks:use(Role, Id) of 
        {ok, NRole} ->
            role_lib:push_base_info(NRole),
            primus:sync_role(NRole),
            {reply, {?true, ?T("设置新英雄成功"), Id}, NRole};
        {false, Reason} ->
            {reply, {?false, Reason, 0}}
    end;

%% @doc 外观激活
handle(10347, {Id}, Role) ->
    case role_looks:do_open(Role, Id) of
        {ok, NRole} ->
            {reply, {?true, ?T("激活成功"), Id}, NRole};
        {false, Reason} ->
            {reply, {?false, Reason, 0}}
    end;

%% @doc 聊天是否隐藏VIP
handle(10348, {IsShow}, Role) ->
    NewIsShow = util:if_true(IsShow =:= 0, 0, 1),
    NRole = var:set_var(Role, other, ?var_other_is_show_vip, NewIsShow),
    role_lib:push_base_info(NRole),
    role_robot:sync_role(NRole),
    {reply, {?true, ?T("设置成功"), NewIsShow}, NRole};

%% 活动资产数据
handle(10350, {}, Role = #role{}) ->
    role_lib:push_holiday_assets(Role),
    {ok};

%% 注册时间&开服时间
handle(10380, {}, #role{reg_time = RegTime}) ->
    {reply, {RegTime, sys_env:get(open_timestamp)}};

%% 客户端执行返回结果
handle(10391, {<<"cli_gm_log", Msg1/binary>>}, _Role) ->
    Msg = util:fbin("~ts==>~ts", [_Role#role.name, Msg1]),
    file:write_file("./cli_gm_log.txt", Msg, [append]),
    {ok};
handle(10391, {Msg}, _Role) ->
    ?INFO("[~ts]动态执行结果:~ts", [_Role#role.name, Msg]),
    file:write_file("./cli_exec_ret.txt", Msg),
    {ok};

handle(10392, {Data, _DataLen}, _Role) ->
    ?INFO("save_file, len=~w ret=~w", [_DataLen, file:write_file("./cli_file.png", Data)]),
    {ok};

%% 服务端通知游客模式超时
handle(10394, {}, Role) ->
    case role_auth_visitors:set_visitors_time(Role) of
        {ok, NRole} ->
            {ok, NRole};
        _ -> ok
    end;

%% 查验身份认证
handle(10395, {Age}, Role = #role{account = Account}) ->
    case ip_mgr:is_white_acc(Account) of
        true -> ?INFO("防沉迷设置年龄:~w", [Age]);
        _ -> skip
    end,
    case role_auth:set_adult_timer(Role, Age) of
        {ok, NRole} ->
            {ok, NRole};
        _ -> ok
    end;


handle(10397, {Status}, Role = #role{combat_pid = CombatPid, is_in_backstage = IsInBack}) ->
    ?DEBUG("backstage,~w status ~w", [Role#role.id, Status]),
    case util:int_to_atom(Status) of
        IsInBack -> {ok};
        NewState ->
            case util:is_process_alive(CombatPid) of
                true -> combat:backstage(Role, Status);
                false -> ignore
            end,
            {ok, Role#role{is_in_backstage = NewState}}
    end;

handle(10399, {<<"pay ", N/binary>>}, Role = #role{id = {Rid, SrvId}, name = Name, account = Account, channel = Channel}) ->
    case sys_env:get(platform) of
        P when P =:= "dev" orelse P =:= "local" orelse P =:= "demo" orelse P =:= "release2" orelse P =:= "verifyios" orelse P =:= "lab" ->
            case catch charge_data:get(?b2i(N)) of
                #charge_data{id = Id, val = Money} ->
                    VarType = case Id of
                        %% 1 -> other;
                        %% 2 -> other;
                        %% 3 -> day;
                        %% 8 -> day;
                        %% 100 -> day;
                        %% _ -> timeout
                        _ -> acc
                    end,
                    case var:get_var(Role, VarType, {pay, Id}) of
                        _ when VarType =:= timeout ->
                            {reply, {?true, ?T("此类型充值暂时关闭")}};
                        V when V =:= 0 orelse VarType =:= acc ->
                            Sn = list_to_binary(lists:concat([gm_, date:unixtime(ms) * 100000000, Rid])),
                            _Ret = db:execute("insert into mod_charge(sn, category, currency_type, status, gold, money, package_id, account, rid, srv_id, name, channel, pay_channel, ctime) values(?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)", [Sn, 3, "CNY", 0, 0, Money, Id, Account, Rid, SrvId, Name, Channel, "GM", date:unixtime()]),
                            charge:notice(Rid, SrvId, Sn),
                            NRole = var:set_var(Role, VarType, {pay, Id}, 1),
                            notice:alert(?T("充值成功")),
                            {reply, {?true, <<"ok">>}, NRole};
                        _ when VarType =:= other ->
                            {reply,{?true, ?T("此类型只能充值一次")}};
                        _ ->
                            {reply,{?true, <<"pay_today">>}}
                    end;
                _ ->
                    {reply, {?true, <<"pay_error">>}}
            end;
        _ ->
            ok
    end;
handle(10399, {GmStr}, Role = #role{id = {_, SrvId}}) ->
    case sys_env:get(platform) of
        P when P =:= "dev" orelse P =:= "local" orelse P =:= "demo" orelse P =:= "release2" orelse P =:= "verifyios" orelse P =:= "lab" ->
            ?INFO("GM ~ts ~ts",[Role#role.name, GmStr]),
            case gm_cmd:do(GmStr, Role) of
                {ok, Msg, Role1} -> {reply, {?true, unicode:characters_to_binary(Msg)}, Role1};
                {ok, Role1} when is_record(Role1, role) -> {reply, {?true, <<"ok">>}, Role1};
                {ok, Msg} -> {reply, {?true, unicode:characters_to_binary(Msg)}};
                {reply, {Msg}} -> {reply, {?true, unicode:characters_to_binary(Msg)}};
                {reply, {Msg}, NewRole} -> {reply, {?true, unicode:characters_to_binary(Msg)}, NewRole};
                {reply, Msg} -> {reply, {?true, unicode:characters_to_binary(Msg)}};
                {error, Msg} -> {reply, {?false, unicode:characters_to_binary(Msg)}};
                {false, Msg} -> {reply, {?false, unicode:characters_to_binary(Msg)}};
                {ok} -> {reply, {?true, <<"ok">>}};
                ok -> {reply, {?true, <<"ok">>}};
                _ERR ->
                    ?INFO("GM命令返回有误!_ERR ~w", [_ERR]),
                    {reply, {?false, <<"gmcmd_error">>}}
            end;
        _ ->
            {ok}
    end;

handle(_Cmd, _Data, _Role) -> {error, unknown_cmd}.
