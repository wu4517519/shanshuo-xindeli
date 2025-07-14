%%----------------------------------------------------
% 公会RPC
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(guild_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").
-include("guild.hrl").
-include("var.hrl").

%% 创建公会
handle(13500, {GName, Sign, ApplyType, ApplyLev, ApplyPower}, Role) ->
    case guild_handle:create(Role, {GName, Sign, ApplyType, ApplyLev, ApplyPower}) of
        {false, Reason} ->
            {reply, {?false, Reason}};
        {ok, NRole} ->
            {reply, {?true, ?T("创建成功")}, NRole}
    end;

%% 获取公会列表
handle(13501, {Page, Flag, Num, SearchName0}, #role{id = RoleId}) ->
    L0 = guild_rank:get_rank_list(),
    L1 = case Flag of 
        1 -> L0;
        _ -> [G || G = #guild_rank{members_max = Max, members_num = Num0} <- L0, Num0 < Max]
    end,
    L2 = case unicode:characters_to_list(SearchName0) of 
        [] -> L1;
        SearchName -> [G || G = #guild_rank{name = GName} <- L0, string:str(unicode:characters_to_list(GName), SearchName) > 0]
    end,
    {NewPage, PageTotal, PageL} = 
    case Num of 
        0 -> {1, 1, L2};
        _ -> util:pages(Num, Page, L2) 
    end,
    ApplyList = guild_mgr:get_role_apply(RoleId),
    Fun = fun(G = #guild_rank{id = Gid}) ->
                  IsApply = case lists:keymember(Gid, #guild_apply.gid, ApplyList) of 
                      true -> ?true;
                      _ -> ?false 
                  end,
                  {G, IsApply}
          end,
    PageL1 = [Fun(G) || G <- PageL],
    N = length(L0),
    {reply, {NewPage, Flag, Num, PageTotal, N, SearchName0, PageL1}};

%% 申请入会
handle(13503, {Gid, GSrvId, Type}, Role) ->
    case guild_invite:req_join(Role, {Gid, GSrvId}, Type) of 
        {false, Reason} ->
            {reply, {?false, Reason, Gid, GSrvId, 0}};
        ok ->
            {ok, Role}
    end;

%% 回应申请加入公会
handle(13505, {Type, Rid, SrvId}, Role) ->
    case guild_invite:reply_join(Role, {Rid, SrvId}, Type) of 
        {false, Reason} ->
            {reply, {Type, Rid, SrvId, ?false, Reason}};
        ok ->
            {reply, {Type, Rid, SrvId, ?true, <<>>}}
    end;

%% 分页请求申请列表信息
handle(13507, {Page, Num}, _Role = #role{guild_bag = #guild_bag{id = GuildId}}) ->
    ApplyList = guild_mgr:apply_list(GuildId),
    {_, PageTotal, ApplyPageL} = case {Page, Num} of
                                     {Page, Num} when Page >= 1 andalso Num >= 1 ->
                                         util:pages(Num, Page, ApplyList);
                                     _ -> {1, 1, ApplyList}
                                 end,
    Fun = fun(#guild_apply{id = ApplyRoleId, name = ApplyName, lev = ApplyLev, face = ApplyFace, power = ApplyPower, vip_lev = ApplyVipLev, face_update_time = FaceUpdateTime, face_file = FaceFile}, Acc) ->
                  IsOnline = case role_query:local_cache(by_id, ApplyRoleId) of
                                 {ok, _} -> ?true;
                                 _ -> ?false
                             end,
                  CliData = {ApplyRoleId, ApplyName, ApplyLev, ApplyFace, ApplyPower, ApplyVipLev, IsOnline, FaceUpdateTime, FaceFile},
                  [CliData | Acc]
          end,
    PageL = lists:foldl(Fun, [], ApplyPageL),
    ?DEBUG("[~ts]分页请求申请列表Page:~w, Num:~w, GuildId:~w", [_Role#role.name, Page, Num, GuildId]),
    {reply, {Page, PageTotal, Num, PageL}};
handle(13507, _Args, _Role) ->
    ok;

%% 从公会踢人
handle(13513, {Rid,SrvId}, Role) ->
    case guild_war_lib:check_can(Role) of
        false ->
            {reply, {Rid, SrvId, ?false, ?T("公会战匹配和进行期间不能移除他人出会")}};
        _ ->
            case guild_handle:kick(Role, {Rid, SrvId}) of
                {false, Reason} ->
                    {reply, {Rid, SrvId, ?false, Reason}};
                ok ->
                    {reply, {Rid, SrvId, ?true, <<>>}}
            end
    end;

%% 退出公会
handle(13514, {}, Role) ->
    case guild_war_lib:check_can(Role) of
        false ->
            {reply, {?false, ?T("公会战匹配和进行期间不能退出公会")}};
        _ ->
            case guild_handle:quit(Role) of
                {false, Reason} ->
                    {reply, {?false, Reason}};
                ok ->
                    ok
            end
    end;

%% @doc 解散公会
handle(13516, {}, Role) ->
    case guild_war_lib:check_can(Role) of
        false ->
            {reply, {?false, ?T("公会战匹配和进行期间不能解散公会")}};
        _ ->
            case guild_handle:disband(Role) of
                {false, Reason} ->
                    {reply, {?false, Reason}};
                ok ->
                    ok
            end
    end;

%% 获取本公会信息
handle(13518, {}, #role{guild_bag = #guild_bag{id = GuildId}}) ->
    case guild_lib:info(by_id, GuildId) of 
        {ok, G} -> {reply, {G, guild_rank:get_rank_idx(GuildId)}};
        _ -> ok 
    end;

%% 获取指定公会成员列表
handle(13519, {}, #role{guild_bag = #guild_bag{id = GuildId}}) ->
    case guild_lib:elem(GuildId, #guild.members) of 
        {ok, Members = [_ | _]} -> {reply, {Members}};
        _ -> ok 
    end;

%% 任命职位
handle(13520, {Rid, SrvId, Post}, Role) ->
    case guild_handle:set_post(Role, {Rid, SrvId}, Post) of 
        {false, Reason} ->
            {reply, {Rid, SrvId, Post, ?false, Reason}};
        ok ->
            {reply, {Rid, SrvId, Post, ?true, <<>>}}
    end;

%% 修改宣言
handle(13521, {Sign}, Role) ->
    case guild_handle:set_sign(Role, Sign) of 
        {false, Reason} ->
            {reply, {?false, Reason}};
        ok ->
            {reply, {?true, <<>>}}
    end;

%% 申请设置
handle(13522, {ApplyType, ApplyLev, ApplyPower}, Role) when ApplyType >= 0 andalso ApplyType =< 2 ->
    case guild_handle:set_apply(Role, ApplyType, ApplyLev, ApplyPower) of
        {false, Reason} ->
            {reply, {?false, Reason}};
        ok ->
            {reply, {?true, <<>>}}
    end;

%% 公会捐献信息
handle(13523, {}, Role) ->
    guild_handle:push_base(Role),
    ok;

%% 捐献处理
handle(13524, {Type}, Role) ->
    role:send_buff_begin(),
    case guild_handle:donate(Role, Type) of 
        {false, Reason} ->
            role:send_buff_clean(),
            {reply, {?false, Reason}};
        {ok, NRole} ->
            role:send_buff_flush(),
            {reply, {?true, <<>>}, NRole}
    end;

%% 成员红包列表信息
handle(13534, {}, Role) ->
    guild_mem_red_packet:push_list(Role),
    ok;

%% 发放成员红包
handle(13535, {Type, Num, Id, Arg}, Role) ->
    role:send_buff_begin(),
    case guild_mem_red_packet:send(Role, Type, Num, Id, Arg) of
        {ok, NRole, #{day_send_num := DaySendNum}} ->
            role:send_buff_flush(),
            {reply, {?true, ?T("发红包成功"), DaySendNum}, NRole};
        {false, Reason} ->
            role:send_buff_clean(),
            {reply, {?false, Reason, 0}}
    end;

%% 领取成员红包
handle(13536, {Id}, Role) ->
    role:send_buff_begin(),
    case guild_mem_red_packet:recv(Role, Id) of
        {ok, NRole, #{type := Type, get_val := Val, day_recv_num := DayRecvNum}} ->
            role:send_buff_flush(),
            {reply, {?true, <<>>, Id, Type, Val, DayRecvNum}, NRole};
        {false, Reason} ->
            role:send_buff_clean(),
            {reply, {?false, Reason, Id, 0, 0, 0}}
    end;

%% 成员红包领取信息
handle(13540, {Id}, #role{guild_bag = #guild_bag{id = GuildId}}) ->
    case ets:lookup(guild_mem_red_packet, {GuildId, Id}) of
        [#g_mem_red_packet{type = Type, name = Name, face_id = FaceId, post = Post, avatar_bid = AvatarBid, max_val = Val, mems = Mems, face_update_time = FaceUpdateTime, face_file = FaceFile}] ->
            {reply, {Id, Type, Name, FaceId, FaceUpdateTime, FaceFile, AvatarBid, Post, Val, Mems}};
        _ ->
            ok
    end;

%% 一键拒绝
handle(13541, {}, Role = #role{guild_bag = #guild_bag{id = GuildId}}) ->
    case guild_member:check_post(Role, verify_request) of 
        true ->
            ets:delete(guild_apply, GuildId),
            {reply, {?true, <<>>}};
        {false, Reason} -> 
            {reply, {?false, Reason}}
    end;

%% 发红包排行
handle(13545, {}, Role) ->
    {reply, {guild_mem_red_packet:recv_rank(Role)}};

%% 成员红包列表信息
handle(13546, {}, Role) ->
    guild_mem_red_packet:push_red_packet_info(Role),
    ok;

%% 招募广告
handle(13558, {}, Role) ->
    case guild_handle:recruit(Role) of 
        {false, Reason} ->
            {reply, {?false, Reason}};
        {ok, NRole} ->
            {reply, {?true, ?T("招募消息发布成功")}, NRole}
    end;

%% 邀请入会
handle(13559, {Rid, SrvId}, Role) ->
    case guild_invite:req_invite(Role, {Rid, SrvId}) of 
        {false, Reason} ->
            {reply, {?false, Reason}};
        ok ->
            ok 
    end;

%% 处理邀请入会信息
handle(13561, {Type, Rid, SrvId}, Role) ->
    case guild_invite:reply_invite(Role, {Rid, SrvId}, Type) of
        {false, Reason} ->
            {reply, {?false, Reason}};
        ok ->
            ok 
    end;
%% 
%% %% 获取本公会排名
%% handle(13562, {}, #role{guild_bag = #guild_bag{id = Gid}}) ->
%%     {reply, {guild_rank:get_rank_idx(Gid)}};

%% 弹劾
handle(13565, {}, Role) ->
    role:send_buff_begin(),
    case guild_handle:impeach(Role) of 
        {false, Reason} ->
            role:send_buff_clean(),
            {reply, {?false, Reason}};
        {ok, NRole} ->
            role:send_buff_flush(),
            {reply, {?true, <<>>}, NRole}
    end;

%% 修改公会名字
handle(13568, {GName}, Role = #role{id = RId, name = RoleName,guild_bag = #guild_bag{name = OldName}}) ->
    role:send_buff_begin(),
    case guild_handle:rename(Role, GName) of
        {false, Msg} ->
            role:send_buff_clean(),
            {reply, {?false, Msg}};
        {ok, NewR} ->
            role:send_buff_flush(),
            Msg = util:format_ex(?T("重大新闻！~s公会会长~s经过慎重考虑后，将公会更名为~s，从此以新的名号纵横大陆！"),
                [color:format({green, OldName}), color:format({name, RId, RoleName}), color:format({green, GName})]),
            notice:broadcast(rumor_left_top, Msg),
            {sync, {?true, ?T("修改成功")}, NewR}
    end;

%% %% 公会合并申请
%% handle(13569, {Gid, GSrvId, Type}, Role) ->
%%     role:send_buff_begin(),
%%     case guild_merge:req(Role, {Gid, GSrvId}, Type) of 
%%         {false, Reason} ->
%%             role:send_buff_clean(),
%%             {reply, {?false, Reason, Gid, GSrvId}};
%%         {ok, NRole} ->
%%             role:send_buff_flush(),
%%             {reply, {?true, <<>>, Gid, GSrvId}, NRole};
%%         ok ->
%%             role:send_buff_flush(),
%%             {reply, {?true, <<>>, Gid, GSrvId}}
%%     end;
%% 
%% %% 公会合并回复处理
%% handle(13570, {Gid, GSrvId, Type}, Role) ->
%%     case guild_merge:reply(Role, {Gid, GSrvId}, Type) of 
%%         {false, Reason} ->
%%             {reply, {?false, Reason, Gid, GSrvId}};
%%         ok ->
%%             {reply, {?true, <<>>, Gid, GSrvId}}
%%     end;
%% 
%% %% 公会合并请求信息 发起方为自己公会
%% handle(13571, {}, Role) ->
%%     guild_merge:push_req(Role),
%%     ok;
%% 
%% %% 公会合并等待回复列表 已方为处理方
%% handle(13572, {}, Role) ->
%%     guild_merge:push_reply(Role),
%%     ok;

%% 公会申请列表红点
handle(13573, {}, #role{guild_bag = #guild_bag{id = GuildId, post = Post}}) ->
    case Post =:= ?guild_post_leader orelse Post =:= ?guild_post_vice_leader of
        true ->
            ApplyList = guild_mgr:apply_list(GuildId),
            case ApplyList of
                [_ | _] ->                              % 有申请列表
                    {reply, {?true}};
                _ -> ok
            end;
        _ -> ok
    end;

%% 领取捐献进度宝箱
handle(13574, {BoxId}, Role) ->
    case guild_handle:donate_box(Role, BoxId) of
        {ok, NewRole} ->
            {reply, {?true, ?T("领取成功"), BoxId}, NewRole};
        {false, Msg} ->
            {reply, {?false, Msg, 0}}
    end;

%% 领取捐献进度宝箱
handle(13576, {Rid, SrvId}, Role) ->
    case guild_invite:welcome(Role, {Rid, SrvId}) of
        ok ->
            {reply, {?true, ?T("欢迎成功，感谢你的善意！")}};
        {false, Msg} ->
            {reply, {?false, Msg}}
    end;

%% 公会日志
handle(13577, {}, #role{guild_bag = #guild_bag{id = GuildId}}) ->
    guild_handle:get_guild_log(GuildId),
    ok;

%% 一键提醒
handle(13579, {Type, List}, #role{guild_bag = #guild_bag{id = GuildId}}) ->
    case guild_handle:one_notice(GuildId, Type, List) of
        {true, Msg} ->
            {reply, {Msg}};
        {false, Msg} ->
            {reply, {Msg}}
    end;

%% 发送公会邮件
%%handle(13580, {Content}, Role) ->
%%    case guild_handle:send_mail(Role, Content) of
%%        {ok, NRole} ->
%%            {reply, {?true, ?T("邮件发送成功")}, NRole};
%%        {false, Msg} ->
%%            {reply, {?false, Msg}}
%%    end;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
