%%----------------------------------------------------
%  公会成员相关处理
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(guild_member).
-export([
    add/2
    ,del/1
    ,gid/1
    ,pack_send/4
    ,login/1
    ,ready/1
    ,logout/1
    ,update/2
    ,update_donate/4
    ,async_update/2
    ,set/2
    ,check_post/2
    ,mems_apply/3
    ,quit_fire/2
    ,join_fire/2
    ,set_lev/2
]).
-include("common.hrl").
-include("role.hrl").
-include("guild.hrl").
-include("assets.hrl").
-include("trigger.hrl").

%% @doc 增加公会成员
-spec add(role_id(), guild_id()) -> ok.
add(RoleId, GuildId) ->
    ets:insert(guild_member, {RoleId, GuildId}).

%% @doc 删除公会成员信息
-spec del(role_id()) -> ok.
del(RoleId) ->
    ets:delete(guild_member, RoleId).

%% @doc 根据角色ID查公会ID
-spec gid(role_id()) -> {ok, guild_id()} | {error, atom()}.
gid(RoleId) ->
    case ets:lookup(guild_member, RoleId) of
        [{RoleId, Gid}] -> {ok, Gid};
        [] -> {error, not_found};
        _ -> {error, fail}
    end.

%% 广播公告
-spec pack_send(#role{}|pid()|#guild{}|[#guild_member{}]|guild_id(), all|{post,atom()}, Cmd::pos_integer(), Data::tuple()) -> ok.
pack_send(#role{guild_bag = #guild_bag{pid = Pid}}, Type, Cmd, Data) ->
    pack_send(Pid, Type, Cmd, Data);
pack_send(Pid, Type, Cmd, Data) when is_pid(Pid) ->
    guild:apply(async, Pid, {?MODULE, pack_send, [Type, Cmd, Data]});
pack_send(#guild{members = Members}, Type, Cmd, Data) ->
    pack_send(Members, Type, Cmd, Data);
pack_send({Gid,GSrvId}, Type, Cmd, Data) ->
    case guild_lib:pid({Gid, GSrvId}) of
        {ok, Pid} -> guild:apply(async, Pid, {?MODULE, pack_send, [Type, Cmd, Data]});
        _ -> skip
    end;
pack_send(Members = [_ | _], Type, Cmd, Data) ->
    do_send(Members, Type, proto_lib:pack(Cmd, Data));
pack_send(_, _Type, _Cmd, _Data) ->
    ok.
do_send([I | T], Type, Bin) ->
    do_send(I, Type, Bin),
    do_send(T, Type, Bin);
do_send(#guild_member{pid = Pid}, all, Bin) when is_pid(Pid) ->
    role:proxy_send(Pid, Bin);
do_send(#guild_member{pid = Pid, post = Post}, {post, Flag}, Bin) when is_pid(Pid) ->
    case check_post(Post, Flag) of
        true -> role:proxy_send(Pid, Bin);
        _ -> skip
    end;
do_send(_, _, _Bin) ->
    ok.

%% @doc 指定成员调用
-spec mems_apply(#guild{} | [#guild_member{}], all | {post, atom()}, tuple()) -> ok.
mems_apply(Pid, Type, Mfa) when is_pid(Pid) ->
    guild:apply(async, Pid, {?MODULE, mems_apply, [Type, Mfa]});
mems_apply({Gid,GSrvId}, Type, Mfa) ->
    case guild_lib:pid({Gid, GSrvId}) of
        {ok, Pid} -> guild:apply(async, Pid, {?MODULE, mems_apply, [Type, Mfa]});
        _ -> skip
    end;
mems_apply(#guild{members = Members}, Type, Mfa) ->
    mems_apply(Members, Type, Mfa);
mems_apply([M | T], Type, Mfa) ->
    mems_apply(M, Type, Mfa),
    mems_apply(T, Type, Mfa);
mems_apply(#guild_member{pid = Pid}, all, Mfa) when is_pid(Pid) ->
    role:apply(async, Pid, Mfa);
mems_apply(#guild_member{pid = Pid, post = Post}, {post, Flag}, Mfa) when is_pid(Pid) ->
    case check_post(Post, Flag) of
        true -> role:apply(async, Pid, Mfa);
        _ -> skip
    end;
mems_apply(_, _Type, _Mfa) ->
    ok.

%% @doc 角色登录处理
-spec login(#role{}) -> ok | {ok, #role{}}.
login(Role = #role{id = RoleId, guild_bag = GuildBag = #guild_bag{id = OldGid}}) ->
    case gid(RoleId) of
        {error, not_found} when OldGid =:= {0, <<>>} ->
            {ok, Role};
        {error, not_found} ->
            case ets:lookup(guild_member_quit, RoleId) of
                [{_, Time}] ->
                    ets:delete(guild_member_quit, RoleId),
                    {ok, quit_fire(Role, {login, Time})};
                _ -> {ok, quit_fire(Role, {login, 1})}
            end;
        {ok, NewGid} ->
            case guild_lib:info(by_id, NewGid) of
                {ok, #guild{id = OldGid, pid = GPid, name = Gname, lev = Lev, members = Members}} ->
                    #guild_member{post = Post} = lists:keyfind(RoleId, #guild_member.id, Members),
                    NRole = Role#role{guild_bag = GuildBag#guild_bag{pid = GPid, name = Gname, lev = Lev, post = Post}},
                    {ok, NewRole} = set_lev(Role, NRole),
                    update(NewRole, sync),
                    {ok, NewRole};
                {ok, #guild{pid = GPid, lev = Lev, name = Gname, members = Members}} -> %% 公会信息变化
                    %% todo 在公会领地要处理出等
                    ?INFO("角色[~ts]公会变化:~w=>~w", [Role#role.name, OldGid, NewGid]),
                    #guild_member{post = Post, join_time = JoinTime} = lists:keyfind(RoleId, #guild_member.id, Members),
                    Role1 = Role#role{guild_bag = GuildBag#guild_bag{id = NewGid, pid = GPid, name = Gname, lev = Lev, post = Post, join_time = JoinTime}},
                    NRole = join_fire(Role1, login),
                    {ok, NewRole} = set_lev(Role, NRole),
                    update(NewRole, sync),
                    {ok, NewRole};
                _Err ->
                    ?ERR("角色[~ts]查找不到公会[~w]数据==~w", [Role#role.name, NewGid, _Err]),
                    ok
            end;
        _Err ->
            ?ERR("角色[~ts]查找公会信息失败:~w", [Role#role.name, _Err]),
            ok
    end.

ready(#role{id = RoleId}) ->
    guild_handle:notice_offline(RoleId),
    ok.

%% @doc 角色退出
-spec logout(#role{}) -> ok.
logout(Role) ->
    update(Role, logout),
    ok.

%% @doc 同步角色信息
-spec update(#role{}, atom()) -> ok.
update(Role = #role{guild_bag = #guild_bag{pid = GPid}}, sync) when is_pid(GPid) ->
    {ok, M} = role_convert:do(guild_member, Role),
    guild:apply(async, GPid, {?MODULE, async_update, [{sync,M}]});
update(Role = #role{guild_bag = #guild_bag{pid = GPid}}, logout) when is_pid(GPid) ->
    {ok, M} = role_convert:do(guild_member, Role),
    guild:apply(async, GPid, {?MODULE, async_update, [{sync,M#guild_member{pid = 0, online = ?false}}]});
update(#role{id = RoleId, guild_bag = #guild_bag{pid = GPid}}, {add_donate, GVal}) when is_pid(GPid) ->
    guild:apply(async, GPid, {guild_member, async_update, [{add_donate, RoleId, GVal}]});
update(#role{id = RoleId, guild_bag = #guild_bag{pid = GPid}}, {update_day_dun_time, DayDunTime}) when is_pid(GPid) ->
    guild:apply(async, GPid, {guild_member, async_update, [{update_day_dun_time, RoleId, DayDunTime}]});
update(#role{id = RoleId, guild_bag = #guild_bag{pid = GPid}}, {update_day_war_time, DayWarTime}) when is_pid(GPid) ->
    guild:apply(async, GPid, {guild_member, async_update, [{update_day_war_time, RoleId, DayWarTime}]});
update(_Role, _) -> ok.

%% @doc 更新角色公会贡献
-spec update_donate(atom(), integer(), #role{}, #role{}) -> ok.
update_donate(_Mod, 13524, _Role, _OldRole) -> ok;
update_donate(_Mod, _Code, Role = #role{assets = #assets{guild = GVal}}, #role{assets = #assets{guild = OldGVal}}) when GVal > OldGVal ->
    update(Role, {add_donate, GVal - OldGVal});
update_donate(_Mod, _Code, _Role, _OldRole) -> ok.

%% @doc 异步公会更新角色信息
-spec async_update(#guild{}, any()) -> ok | {ok, #guild{}}.
async_update(Guild = #guild{members = Members}, {sync, #guild_member{id = RoleId, pid = Pid, name = Name, lev = Lev, sex = Sex, power = Power, face = Face, online = Online, login_time = LoginTime, avatar_bid = AvatarBaseId, active_lev = ActiveLev, look_id = LookId, face_update_time = FaceUpdateTime, face_file = FaceFile}}) ->
    case lists:keyfind(RoleId, #guild_member.id, Members) of
        M = #guild_member{post = ?guild_post_leader} ->
            NewM = M#guild_member{id = RoleId, pid = Pid, name = Name, lev = Lev, sex = Sex, face = Face, online = Online, login_time = LoginTime, power = Power, avatar_bid = AvatarBaseId, active_lev = ActiveLev, look_id = LookId, face_update_time = FaceUpdateTime, face_file = FaceFile},
            NewMembers = lists:keyreplace(RoleId, #guild_member.id, Members, NewM),
            NewGuild = Guild#guild{members = NewMembers, leader_name = Name},
            case Guild of 
                #guild{leader_name = Name} -> skip;
                _ ->
                    log_http:guild_sync(NewGuild)
            end,
            case Online of  %% 会长上线/下线，取消/重置邮件定时器
                ?true ->
                    guild:unset_timer(vice_leader_mail),
                    guild:unset_timer(normal_mail);
                _ ->
                    guild:set_timer(vice_leader_mail, LoginTime, Name, RoleId, 1),
                    guild:set_timer(normal_mail, LoginTime, Name, RoleId, 2)
            end,
            NewGuild1 = NewGuild#guild{vice_leader_mail = 0, normal_mail = 0},  %% 会长登录状态改变后重置邮件状态
                %% pack_send(Guild, all, 13542, {0, [NewM]}),
            guild:sync_cache(NewGuild1, true),
            put(guild_member_update, ?true),
            {nosync, NewGuild1};
        M = #guild_member{} ->
            NewM = M#guild_member{id = RoleId, pid = Pid, name = Name, lev = Lev, sex = Sex, face = Face, online = Online, login_time = LoginTime, power = Power, avatar_bid = AvatarBaseId, active_lev = ActiveLev, look_id = LookId, face_update_time = FaceUpdateTime, face_file = FaceFile},
            NewMembers = lists:keyreplace(RoleId, #guild_member.id, Members, NewM),
            NewGuild = Guild#guild{members = NewMembers},
            %% pack_send(Guild, all, 13542, {0, [NewM]}),
            guild:sync_cache(NewGuild, false),
            put(guild_member_update, ?true),
            {nosync, NewGuild};
        _ -> ok
    end;
async_update(Guild = #guild{members = Members}, {add_donate, RoleId, Val}) ->
    case lists:keyfind(RoleId, #guild_member.id, Members) of
        M = #guild_member{donate = Donate, day_donate = DayDonate} ->
            NewM = M#guild_member{donate = Donate + Val, day_donate = DayDonate + Val},
            NewMembers = lists:keyreplace(RoleId, #guild_member.id, Members, NewM),
            NewGuild = Guild#guild{members = NewMembers},
            guild:sync_cache(NewGuild, false),
            {nosync, NewGuild};
        _ ->
            ok
    end;
async_update(Guild = #guild{members = Members}, {update_day_dun_time, RoleId, DayDunTime}) ->
    case lists:keyfind(RoleId, #guild_member.id, Members) of
        M = #guild_member{} ->
            NewM = M#guild_member{day_dun_time = DayDunTime},
            NewMembers = lists:keyreplace(RoleId, #guild_member.id, Members, NewM),
            NewGuild = Guild#guild{members = NewMembers},
            guild:sync_cache(NewGuild, false),
            {nosync, NewGuild};
        _ ->
            ok
    end;
async_update(Guild = #guild{members = Members}, {update_day_war_time, RoleId, DayWarTime}) ->
    case lists:keyfind(RoleId, #guild_member.id, Members) of
        M = #guild_member{} ->
            NewM = M#guild_member{day_war_time = DayWarTime},
            NewMembers = lists:keyreplace(RoleId, #guild_member.id, Members, NewM),
            NewGuild = Guild#guild{members = NewMembers},
            guild:sync_cache(NewGuild, false),
            {nosync, NewGuild};
        _ ->
            ok
    end;
async_update(Guild = #guild{members = Members}, {mem_del, RoleId}) ->
    case lists:keyfind(RoleId, #guild_member.id, Members) of
        #guild_member{post = Post, name = Name} ->
            ?INFO("角色[~ts]清掉公会信息:~ts", [Name, Guild#guild.name]),
            case lists:keydelete(RoleId, #guild_member.id, Members) of 
                [] ->
                    {ok, NewGuild} = guild_handle:do_disband(Guild#guild{members = []}, sys),
                    {stop, normal, NewGuild};
                [M = #guild_member{id = LeaderId, name = LeaderName} | T] when Post =:= ?guild_post_leader -> 
                    NewMembers = [M#guild_member{post = ?guild_post_leader} | T],
                    NewGuild = Guild#guild{members = NewMembers, members_num = length(NewMembers), leader_id = LeaderId, leader_name = LeaderName},
                    guild_lib:switch_leader(NewGuild),
                    guild:sync_cache(NewGuild, true),
                    log_http:guild_sync(NewGuild),
                    {nosync, NewGuild};
                NewMembers -> 
                    NewGuild = Guild#guild{members = NewMembers, members_num = length(NewMembers)},
                    guild:sync_cache(NewGuild, false),
                    {nosync, NewGuild}
            end;
        _ ->
            ok
    end;
async_update(Guild, _Data) ->
    ?ERR("公会[~ts]接收到更新角色信息:~w", [Guild#guild.name, _Data]),
    ok.

%% @doc 异步设置角色公会数据
-spec set(#role{}, tuple() | list()) -> {ok, #role{}}.
set(Role, []) ->
    {ok, Role};
set(Role, [I | T]) ->
    case set(Role, I) of
        {ok, NRole} -> set(NRole, T);
        _ -> set(Role, T)
    end;
set(Role, {quit, Flag}) ->
    ets:delete(guild_member_quit, Role#role.id),
    NRole = quit_fire(Role, {Flag, date:unixtime()}),
    role_lib:push_base_info(NRole),
    friend:save_info(NRole), %% 广播给好友
    {ok, NRole};
set(Role = #role{guild_bag = GuildBag = #guild_bag{id = {0, <<>>}}}, {join_guild, GuildId, GPid, GName, GLev, #guild_member{post = Post, join_time = JoinTime}}) ->
    Role1 = Role#role{guild_bag = GuildBag#guild_bag{id = GuildId, name = GName, pid = GPid, lev = GLev, join_time = JoinTime, post = Post}},
    NRole = join_fire(Role1, online),
    {ok, NewRole} = set_lev(Role, NRole),
    FirstRole = guild_dun_lib:reset_first(NewRole),
    sys_conn:pack_send(21320, {guild_dun_lib:get_award_info(FirstRole)}),
    update(FirstRole, sync),
    {ok, FirstRole};
set(Role = #role{guild_bag = GuildBag = #guild_bag{id = GuildId}}, {set_post, GuildId, Post}) ->
    NRole = Role#role{guild_bag = GuildBag#guild_bag{post = Post}},
    role_lib:push_base_info(NRole),
    {ok, NRole};
set(Role = #role{guild_bag = GuildBag = #guild_bag{id = GuildId}}, {set_lev, GuildId, GLev}) ->
    NRole = Role#role{guild_bag = GuildBag#guild_bag{lev = GLev}},
    role_lib:push_base_info(NRole),
    {ok, NewRole} = set_lev(Role, NRole),
    {ok, NewRole};
set(Role = #role{guild_bag = GuildBag = #guild_bag{id = GuildId}}, {set_name, GuildId, Gname}) ->
    NRole = Role#role{guild_bag = GuildBag#guild_bag{name = Gname}},
    role_lib:push_base_info(NRole),
    {ok, NRole};
set(Role = #role{guild_bag = GuildBag = #guild_bag{id = OldGuildId}}, {switch_guild, OldGuildId, GuildId, GPid, Gname, GLev, Post}) ->
    NRole = Role#role{guild_bag = GuildBag#guild_bag{id = GuildId, name = Gname, pid = GPid, lev = GLev, post = Post}},
    {ok, NewRole} = set_lev(Role, NRole),
    role_lib:push_base_info(NewRole),
    friend:save_info(NewRole), %% 广播给好友
    {ok, NewRole};
set(Role = #role{}, {set_first}) ->
    NewRole = guild_dun_lib:reset_first(Role),
    sys_conn:pack_send(21320, {guild_dun_lib:get_award_info(NewRole)}),
    {ok, NewRole};
set(_Role, _I) ->
    ?ERR("角色[~ts]处理公会信息~w错误:~w", [_Role#role.name, _Role#role.guild_bag, _I]),
    ok.

%% @doc 退出公会处理
-spec quit_fire(#role{}, tuple()) -> #role{}.
quit_fire(Role = #role{id = RoleId, guild_bag = GuildBag = #guild_bag{id = GuildId, quit_time = OldQuitTime}}, {Flag, QuitTime0}) ->
    QuitTime =
    case Flag of
        sys_kick -> OldQuitTime;
        kick -> 1;
        disband -> 1;
        leader_disband when OldQuitTime =:= 0 -> 1; %% 会长再次加入公会增加12小时CD（第二次生效）
        _ when QuitTime0 =:= 0 -> OldQuitTime;
        _ when OldQuitTime =:= 0 -> 1; %% 第一次退会 无CD
        %% login -> 1;
        _ -> max(1, QuitTime0)
    end,
    QuitPost = util:if_true(Flag =:= leader_disband, 1, 0),
    NRole = Role#role{guild_bag = GuildBag#guild_bag{id = ?guild_null_id, name = <<>>, pid = 0, post = 0, lev = 0, join_time = 0, quit_time = QuitTime, true_quit_time = date:unixtime(), quit_post = QuitPost}},
    {ok, NewRoleT} = guild_skill:disable(NRole),
    NewRole = guild_dun_lib:clean_dps(NewRoleT),
    guild_rank:exit_guild(GuildId, RoleId),
    arena_mgr:sync_role(NewRole, guild),
    sky_ladder_mgr:sync_role(NewRole, guild),
    MsgLog1 = util:fbin(?T("退出了公会。"), []),
    guild_handle:add_guild_log(RoleId, Role#role.name, GuildBag#guild_bag.pid, MsgLog1, ?guild_oth_log),
    NewRole.

%% @doc 进入公会
-spec join_fire(#role{}, create|login|online) -> #role{}.
join_fire(Role = #role{id = RoleId, guild_bag = GuildBag = #guild_bag{id = GuildId, name = GName}}, Flag) ->
    case Flag of
        login -> skip;
        _ -> role_lib:push_base_info(Role)
    end,
    Role1 = guild_quest:join_guild(Role),
    GLeaderName = case guild_lib:elem(GuildId, #guild.leader_name) of
                      {ok, GLeaderNameT} -> GLeaderNameT;
                      _ -> <<>>
                  end,
    Evts = case Flag of
               create -> [#evt_guild_join{}];
               _ ->
                   [#evt_guild_join{}, #r_evt_join_guild{cache = #{guild_name => GName, guild_leader_role_name => GLeaderName}}]
           end,
    %%给加入公会的玩家禁止打当前的公会秘境Boss
    Role2 = guild_secret_area_lib:ban_boss(Role1),
    NewRole = role_trigger:fire(Evts, Role2),
    friend:save_info(NewRole), %% 广播给好友
    guild_mgr:del_role_apply(RoleId),
    arena_mgr:sync_role(NewRole, guild),
    sky_ladder_mgr:sync_role(NewRole, guild),
    MsgLog2 = util:fbin(?T("加入了公会。"), []),
    guild_handle:add_guild_log(RoleId, Role#role.name, GuildBag#guild_bag.pid, MsgLog2, ?guild_oth_log),
    NewRole.

%% @doc 判断权限
-spec check_post(#role{} | #guild_member{} | non_neg_integer(), atom()) -> true | {false, bitstring()}.
check_post(#role{guild_bag = #guild_bag{post = Post, pid = GPid}}, Flag) when is_pid(GPid) ->
    check_post(Post, Flag);
check_post(#guild_member{post = Post}, Flag) ->
    check_post(Post, Flag);
check_post(Post, Flag) when is_integer(Post) andalso is_integer(Flag) ->
    case Post =:= Flag of
        true -> true;
        _ -> {false, ?T("权限不足")}
    end;
check_post(Post, Flag) when is_integer(Post) ->
    #guild_position{limit = LimitIds} = guild_data:get_position(Post),
    case lists:member(guild_data:get_limit_id(Flag), LimitIds) of
        true -> true;
        _ -> {false, ?T("权限不足")}
    end;
check_post(_, _) ->
    {false, ?T("权限不足")}.

%% @doc 设置等级
-spec set_lev(Role :: #role{}, NRole :: #role{}) -> {ok, #role{}}.
set_lev(Role, NRole) ->
    {ok, NewRole} = guild_skill:set_lev(Role, NRole),
    {ok, NewRole}.
