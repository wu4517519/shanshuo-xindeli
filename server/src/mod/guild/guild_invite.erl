%%----------------------------------------------------
% 公会邀请／申请处理
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(guild_invite).
-export([
    req_join/3
    ,apply_req_join/2
    ,reply_join/3
    ,apply_reply_join/2
    ,req_invite/2
    ,req_invite_apply/2
    ,reply_invite/3
    ,welcome/2
]).
-include("common.hrl").
-include("role.hrl").
-include("guild.hrl").
-include("gain.hrl").
-include("log.hrl").
-include("say.hrl").
-include_lib("stdlib/include/ms_transform.hrl").

%% @doc 申请入会
-spec req_join(#role{}, guild_id(), 1..2) -> ok | {false, bitstring()}.
req_join(#role{id = RoleId, lev = Lev}, GuildId = {Gid, GSrvId}, 2) ->
    case Lev >= ?guild_min_lev of
        true ->
            ets:match_delete(guild_apply, #guild_apply{id = RoleId, gid = GuildId, _='_'}),
            sys_conn:pack_send(13503, {?true, <<>>, Gid, GSrvId, ?false}),
            ok;
        _ -> {false, ?T("等级不足")}
    end;
req_join(Role = #role{id = RoleId, lev = Lev, power = Power, guild_bag = #guild_bag{id = {0, <<>>}, quit_time = QuitTime}}, GuildId, Type) ->
    case check_req_join(Role) of
        true ->
            Now = date:unixtime(),
            case Now > QuitTime + ?guild_quit_time_out of
                true when Type =:= 0 -> %% 快速申请
                    {ok, M} = role_convert:do(guild_apply, Role),
                    L = ets:select(guild_list, ets:fun2ms(fun(#guild{id = Gid, pid = GPid, apply_lev = ApplyLev, apply_type = ApplyType, members_num = Num, members_max = Max, apply_power = ApplyPower}) when Lev >= ApplyLev andalso Max > Num andalso ApplyType =/= ?guild_apply_close andalso Power >= ApplyPower -> {Gid, GPid, ApplyType} end)),
                    case [{Gid, GPid} || {Gid, GPid, ?guild_apply_auto} <- L] of
                        [{_Gid, GPid} | _] ->
                            guild:apply(async, GPid, {?MODULE, apply_req_join, [M]}),
                            ok;
                        _ when L =:= [] ->
                            {false, ?T("没有满足条件的公会")};
                        _ ->
                            ApplyList = guild_mgr:get_role_apply(RoleId),
                            [guild:apply(async, GPid, {?MODULE, apply_req_join, [M]}) || {Gid, GPid, _} <- L, not lists:keymember(Gid, #guild_apply.gid, ApplyList)],
                            ok
                    end;
                true ->
                    case guild_lib:pid(GuildId) of
                        {ok, GPid} ->
                            {ok, M} = role_convert:do(guild_apply, Role),
                            guild:apply(async, GPid, {?MODULE, apply_req_join, [M]}),
                            ok;
                        _ ->
                            {false, ?T("公会不存在")}
                    end;
                _ ->
                    {false, util:fbin(?T("退公会不足12小时，~ts后重新加入新公会"), [format:sec(QuitTime + ?guild_quit_time_out - Now)])}
            end;
        {false, Msg} ->
            {false, Msg}
    end;
req_join(_Role, _GuildId, _Type) ->
    {false, ?T("你有公会啦")}.

%% @doc 检查申请加入公会条件
check_req_join(Role = #role{lev = Lev}) ->
    case Lev >= ?guild_min_lev of
        true ->
            Conds = city_data:activate_cond(7),
            city_lib:check_activate_cond(Role, Conds);
        false ->
            {false, ?T("等级不足，不能申请入公会")}
    end.

%% @doc 申请入会处理 公会进程
-spec apply_req_join(#guild{}, #guild_member{}) -> ok | {ok, #guild{}} | {sync, #guild{}}.
apply_req_join(#guild{apply_lev = NeedLev, id = {Gid, GSrvId}}, #guild_apply{pid = RolePid, lev = Lev}) when Lev < NeedLev ->
    role:pack_send(proxy, RolePid, 13503, {?false, ?T("等级达不到该公会要求"), Gid, GSrvId, 0}),
    ok;
apply_req_join(#guild{apply_power = NeedPower, id = {Gid, GSrvId}}, #guild_apply{pid = RolePid, power = Power}) when Power < NeedPower ->
    role:pack_send(proxy, RolePid, 13503, {?false, ?T("战力达不到该公会要求"), Gid, GSrvId, 0}),
    ok;
apply_req_join(#guild{apply_type = ?guild_apply_close, id = {Gid, GSrvId}}, #guild_apply{pid = RolePid}) ->
    role:pack_send(proxy, RolePid, 13503, {?false, ?T("该公会已关闭入会申请"), Gid, GSrvId, 0}),
    ok;
apply_req_join(G = #guild{id = GuildId = {Gid, GSrvId}, members_max = MemMax, members_num = MemNum, apply_type = ApplyType}, M = #guild_apply{id = RoleId, pid = RolePid, name = Name, face = Face, lev = Lev, vip_lev = VipLev, power = Power}) ->
    ApplyList = guild_mgr:apply_list(GuildId),
    case lists:keyfind(RoleId, #guild_apply.id, ApplyList) of
        false when length(ApplyList) >= 30 ->
            role:pack_send(proxy, RolePid, 13503, {?false, ?T("该公会申请数量已达上限"), Gid, GSrvId, 0}),
            ok;
        false when MemMax =< MemNum ->
            role:pack_send(proxy, RolePid, 13503, {?false, ?T("该公会人数已达上限"), Gid, GSrvId, 0}),
            ok;
        _ when ApplyType =:= ?guild_apply_auto -> %% 自动审批
            case ets:insert_new(guild_member, {RoleId, {Gid, GSrvId}}) of
                true ->
                    Now = date:unixtime(),
                    M1 = #guild_member{id = RoleId, name = Name, face = Face, lev = Lev, post = ?guild_post_normal, vip_lev = VipLev, login_time = Now, join_time = Now, online = ?true, power = Power},
                    guild:apply(async, self(), {?MODULE, apply_reply_join, [{req_join, RoleId, RolePid, M1}]}),
                    ok;
                _ ->
                    role:pack_send(proxy, RolePid, 13503, {?false, ?T("当前已加入公会"), Gid, GSrvId, 0}),
                    ok 
            end;
        false ->
            ets:insert(guild_apply, M#guild_apply{gid = GuildId}),
            Fun = fun(_R) ->
                          notice_below:send(join_guild),
                          ok
                  end,
            guild_member:mems_apply(G, {post, verify_request}, {Fun, []}),
            role:pack_send(proxy, RolePid, 13503, {?true, <<>>, Gid, GSrvId, ?true}),
            ok;
        _ ->
            role:pack_send(proxy, RolePid, 13503, {?true, ?T("已经申请加入该公会，请耐心等待"), Gid, GSrvId, 0}),
            ok
    end.

%% @doc 进入公会回应
-spec reply_join(#role{}, role_id(), 1|2) -> ok | {false, bitstring()}.
reply_join(Role = #role{id = RoleId, pid = RolePid, guild_bag = #guild_bag{id = {Gid,GSrvId}, pid = GPid}}, TarRoleId, Agree) when Gid > 0 andalso is_pid(GPid) ->
    case guild_member:check_post(Role, verify_request) of
        true when Agree =:= ?true ->
            case ets:match_object(guild_apply, #guild_apply{gid = {Gid,GSrvId}, id = TarRoleId, _ = '_'}) of
                [A = #guild_apply{id = Id, name = Name, face = Face, lev = Lev, vip_lev = VipLev, power = Power}] ->
                    ets:match_delete(guild_apply, A),
                    case ets:insert_new(guild_member, {TarRoleId, {Gid, GSrvId}}) of
                        true ->
                            Now = date:unixtime(),
                            M = #guild_member{id = Id, name = Name, face = Face, lev = Lev, post = ?guild_post_normal, vip_lev = VipLev, login_time = Now, join_time = Now, online = ?false, power = Power},
                            guild:apply(async, GPid, {?MODULE, apply_reply_join, [{reply_join, RoleId, RolePid, M}]}),
                            ok;
                        _ ->
                            {false, ?T("对方已加入其它公会")}
                    end;
                _ ->
                    {false, ?T("玩家已加入其它公会")}
            end;
        true ->
            ets:match_delete(guild_apply, #guild_apply{gid = {Gid,GSrvId}, id = TarRoleId, _ = '_'}),
            ok;
        {false, Reason} ->
            {false, Reason}
    end;
reply_join(_, _Rid, _) ->
    {false, ?T("你没有公会")}.

%% @doc 进入公会回应 公会进程
-spec apply_reply_join(#guild{}, tuple()) -> ok | {ok, #guild{}} | {sync, #guild{}}.
apply_reply_join(G = #guild{id = GuildId, name = GName, lev = GLev, members = Members, members_max = MemMax, members_num = MemNum}, {_Flag, _, RolePid, M = #guild_member{id = TarRoleId = {TarId, TarSrvId}, name = TarName}}) when MemMax > MemNum ->
    case lists:keyfind(TarRoleId, #guild_member.id, Members) of
        false ->
            NewMembers = [M | Members],
            NewG = G#guild{members = NewMembers, members_num= length(NewMembers)},
            role_lib:cast(by_id, TarRoleId, {guild_member, set, [{join_guild, GuildId, self(), GName, GLev, M}]}),
            guild_mgr:del_role_apply(TarRoleId),
            guild_member:pack_send(G, all, 13542, {1, [M]}),
            guild_member:pack_send(G, all, 13518, {NewG, -1}),
            notice:alert({role_pid, RolePid}, util:fbin(?T("~ts成功加入公会"), [TarName])),
            notice:broadcast(guild, NewMembers, sys_guild, color:msg(?T("冒险家~ts加入了公会，大家快来围观萌新啦！~ts"), [{name,TarRoleId,TarName},{href, {?click_type_guild_welcome, deep_green, [TarId, TarSrvId], ?T("【欢迎新人】")}}])),
            mail:send(TarRoleId, {?T("公会通知"), color:msg(?T("恭喜您，通过了审批，成功加入~ts公会，成为大家庭的一员"), [{string,{rumor_guild,GName}}]), [], [], ?mail_remark_guild_join}),
            guild_mem_red_packet:push_list(TarRoleId, GuildId),
            log_http:guild_sync(NewG),
            {sync, NewG};
        _ ->
            ok
    end;
apply_reply_join(_, {_Flag, _, RolePid, #guild_member{id = TarRoleId}}) ->
    notice:alert({role_pid, RolePid}, ?T("公会人数已满")),
    guild_member:del(TarRoleId),
    ok.

%% @doc 邀请加入公会
-spec req_invite(#role{}, role_id()) -> {false, bitstring()} | ok.
req_invite(Role = #role{id = RoleId, name = Name, guild_bag = #guild_bag{id = Gid, name = Gname, pid = GPid}}, TarRoleId) when is_pid(GPid) ->
    case guild_member:check_post(Role, invite_join_guild) of
        {false, Reason} ->
            {false, Reason};
        true ->
            case role_query:pid(by_id, TarRoleId) of  
                {ok, TarPid} ->
                    case guild_member:gid(TarRoleId) of 
                        {error, not_found} ->
                            ApplyList = guild_mgr:apply_list(Gid),
                            case lists:keymember(TarRoleId, #guild_apply.id, ApplyList) of 
                                true ->
                                    {false, ?T("对方已在申请列表中，请前往申请列表处理")};
                                _ ->
                                    case guild_lib:elem(Gid, [#guild.members_num, #guild.members_max, #guild.apply_lev, #guild.apply_power]) of
                                        {ok, [MemNum, MemMax, ApplyLev, ApplyPower]} when MemNum < MemMax ->
                                            Now = date:unixtime(),
                                            role:apply(async, TarPid, {?MODULE, req_invite_apply, [{RoleId, Name, Gid, Gname, ApplyLev, Now, ApplyPower}]}),
                                            ok;
                                        _ ->
                                            {false, ?T("公会人数已满")}
                                    end
                            end;
                        {ok, Gid} ->
                            {false, ?T("对方已在公会中")};
                        _ ->
                            {false, ?T("对方已有公会")}
                    end;
                _ ->
                    {false, ?T("对方不在线")}
            end
    end;
req_invite(_Role, _TarRoleId) ->
    {false, ?T("你没有公会")}.

%% @doc 接收到公会邀请
-spec req_invite_apply(#role{}, tuple()) -> ok | {ok, #role{}}.
req_invite_apply(Role = #role{guild_bag = #guild_bag{id = {0, _}, quit_time = QuitTime}, lev = Lev, power = Power}, {{InviteRid, InviteSrvId}, InviteName, Gid, Gname, ApplyLev, Now, ApplyPower}) ->
    MinLev = ?guild_min_lev,
    TimeOut = ?guild_quit_time_out,
    case get({guild_invite, {InviteRid, InviteSrvId}}) of
        _ when Now - QuitTime < TimeOut ->
            notice:alert({InviteRid, InviteSrvId}, util:fbin(?T("对方退公会不足12小时，~ts后才加入新公会"), [format:sec(QuitTime + TimeOut - Now)]));
        _ when Lev < MinLev orelse Lev < ApplyLev ->
            notice:alert({InviteRid, InviteSrvId}, ?T("玩家等级达不到公会要求"));
        _ when Power < ApplyPower ->
            notice:alert({InviteRid, InviteSrvId}, ?T("玩家战力达不到公会要求"));
        %% #{time := Time} when Now - Time < 180 -> %% 
        %%     notice:alert({InviteRid, InviteSrvId}, ?T("已邀请过玩家，请等待对方处理"));
        _ ->
            put({guild_invite, {InviteRid, InviteSrvId}}, #{name => InviteName, gid => Gid, gname => Gname, time => Now}),
            sys_conn:pack_send(13560, {InviteRid, InviteSrvId, InviteName, Gname}),
            notice:alert({InviteRid, InviteSrvId}, ?T("邀请已发送，请等待对方处理")),
            notice_below:send(Role, invite_join_guild, [{1, InviteRid}], [{1,InviteSrvId}, {2, InviteName}, {3, Gname}])
    end,
    ok;
req_invite_apply(_, {InviteRoleId, _InviteName, _Gid, _Gname, _ApplyLev, _Now, _ApplyPower}) ->
    notice:alert(InviteRoleId, ?T("对方已有公会")),
    ok.

%% @doc 处理邀请加入公会消失
-spec reply_invite(#role{}, role_id(), 1..2) -> {false, bitstring()} | ok.
reply_invite(Role = #role{id = RoleId, lev = Lev, pid = RolePid, guild_bag = #guild_bag{id = {0, _}, quit_time = QuitTime}}, InviteRoleId, 1) ->
    case Lev >= ?guild_min_lev of
        true ->
            Now = date:unixtime(),
            TimeOut = ?guild_quit_time_out,
            case erase({guild_invite, InviteRoleId}) of
                #{} when Now - QuitTime < TimeOut ->
                    {false, util:fbin(?T("退公会不足12小时，~ts后重新加入新公会"), [format:sec(QuitTime + TimeOut - Now)])};
                #{gid := Gid} ->
                    case ets:insert_new(guild_member, {RoleId, Gid}) of
                        true ->
                            {ok, M1} = role_convert:do(guild_member, Role),
                            M = M1#guild_member{post = ?guild_post_normal},
                            guild:apply(async, Gid, {?MODULE, apply_reply_join, [{reply_invite, RoleId, RolePid, M}]}),
                            ok;
                        _ ->
                            {false, ?T("当前已加入其他公会")}
                    end;
                _ ->
                    {false, ?T("没有收到邀请信息")}
            end;
        false ->
            {false, ?T("等级不足，不能加入公会")}
    end;
reply_invite(_Role, InviteRoleId, _Type) ->
    erase({guild_invite, InviteRoleId}),
    ok.

%% 欢迎新人
welcome(#role{id = RoleId }, RoleId) ->
    {false, ?T("自己欢迎自己！")};
welcome(Role = #role{id = _Rid, name = _Name, guild_bag = #guild_bag{id = GuildId, pid = _GPid}}, TarRoleId) ->
    case guild_lib:elem(GuildId, #guild.members) of
        {ok, Members = [_ | _]} ->
            case lists:keyfind(TarRoleId, #guild_member.id, Members) of
                #guild_member{name = TarName} ->
                    case get(guild_welcome) of
                        List when is_list(List) ->
                            case lists:member(TarRoleId, List) of
                                true ->
                                    {false, ?T("萌新表示谢谢！")};
                                _ ->
%%                                    notice:broadcast(guild, {GPid, true}, sys_guild, color:msg(?T("会友~ts欢迎~ts加入公会大家庭，撒花鼓掌！"), [{name,Rid,Name}, {name,TarRoleId,TarName}])),
                                    Msg = color:msg(?T("欢迎~ts加入公会大家庭，撒花鼓掌！"), [{name,TarRoleId,TarName}]),
                                    say:speak(Role, #{from => sys, msg => Msg, len => 0, channel => ?say_channel_guild}),
                                    put(guild_welcome, [TarRoleId | List]),
                                    ok
                            end;
                        _ ->
%%                            notice:broadcast(guild, {GPid, true}, sys_guild, color:msg(?T("会友~ts欢迎~ts加入公会大家庭，撒花鼓掌！"), [{name,Rid,Name}, {name,TarRoleId,TarName}])),
                            Msg = color:msg(?T("欢迎~ts加入公会大家庭，撒花鼓掌！"), [{name,TarRoleId,TarName}]),
                            say:speak(Role, #{from => sys, msg => Msg, len => 0, channel => ?say_channel_guild}),
                            put(guild_welcome, [TarRoleId]),
                            ok
                    end;
                _ ->
                    {false, ?T("萌新害羞地躲了起来！")}
            end;
        _ ->
            {false, ?T("出了些问题请稍后再试！")}
    end.

