%%----------------------------------------------------
% 私聊
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(say_private).
-export([
    say/4
    ,do_del_private_offine_msg/2
]).
-include("common.hrl").
-include("role.hrl").
-include("say.hrl").
-include("friend.hrl").
-include("role_base.hrl").
-include("avatar.hrl").
-include("vip.hrl").
-include("trigger.hrl").
-include("invite_code.hrl").

%% @doc 私聊信息处理
-spec say(#role{}, role_id(), non_neg_integer(), bitstring()) -> {false, bitstring()} | {false, binary(), #role{}} | ok.
say(#role{id = RoleId}, RoleId, _Len, _Msg) ->
    {false, ?T("不能给自己发送信息")};
say(Role = #role{id = RoleId = {FromRid, FromSrvId}, m_vip = #m_vip{lev = VipLev}, capacity = Capacity, name = FromName, lev = FromLev, career = FromCareer, sex = FromSex, face_id = FromFaceId, m_avatar = #m_avatar{used = HeadBid}, m_say = #m_say{used = ChatBubbleBid}}, ToRoleId = {ToId, ToSrvId}, Len, Msg) ->
    CheckL = [lev, cd, emulator, msg_len, sys_ban, ad, banned, repeak2, freqcy],
    case say:do_check_speak(CheckL, Role, #{channel => ?say_channel_private, len => Len, msg => Msg, to_rid => ToRoleId}) of
        {false, Reason} ->
            {false, Reason};
        {false, Reason, NRole} ->
            {false, Reason, NRole};
        {send_self, Reason, NRole} -> %% 只回发给自己
            {false, Reason, NRole};
        ok ->
            case sns_black:is_black(RoleId, ToRoleId) of
                true ->
                    {false, ?T("不能给自己黑名单中的玩家发信息")};
                false ->
                    case get_target_info(Role, ToRoleId) of 
                        {false, Reason} ->
                            {false, Reason};
                        {ok, #{lev := ToLev, vip_lev := ToVipLev}} ->
                            case check_lev(Role, #{to_lev => ToLev, to_vip_lev => ToVipLev}) of
                                {false, Reason} ->
                                    {false, Reason};
                                true ->
                                    {SayMsg, KeyWords} = keyword:filter_return_keyword(Msg),
                                    Now = date:unixtime(),
                                    log:chat(Role, ?say_channel_private, util:fbin("~w_~s",[ToId, ToSrvId]), Msg, KeyWords),
                                    {_, FromFaceFile, FromFaceUpdateTime} = role_face:face_info(Role),
                                    case role_query:rec(by_id, ToRoleId, role_base) of
                                        {ok, #role_base{id = {ToRid,ToSrvId}, conn_pid = ToConnPid, name = ToName, lev = ToLev1, career = ToCareer, sex = ToSex, face_id = ToFaceId, face_update_time = FaceUpdateTime, face_file = FaceFile}} ->
                                            role:pack_send(Role, 12721, {1, ToRid, ToSrvId, ToName, ToLev1, ToCareer, ToFaceId, Len, SayMsg, ToSex, VipLev, Capacity, HeadBid, ChatBubbleBid, Now, FaceUpdateTime, FaceFile}),
                                            case role_lib:is_deposit(ToConnPid) of
                                                true ->
                                                    SendMsg = #say_msg{len = Len, msg = SayMsg, tick = Now},
                                                    SaySend = #say_send{id = RoleId, name = FromName, lev = FromLev, career = FromCareer, face_id = FromFaceId, sex = FromSex, vip_lev = VipLev, capacity = Capacity, head_bid = HeadBid, chat_bubble = ChatBubbleBid, msg_list = [SendMsg], face_update_time = FromFaceUpdateTime, face_file = FromFaceFile},
                                                    do_add_private_offine_msg(RoleId, ToRoleId, SaySend);
                                                false ->
                                                    role:pack_send(ToConnPid, 12721, {2, FromRid, FromSrvId, FromName, FromLev, FromCareer, FromFaceId, Len, SayMsg, FromSex, VipLev, Capacity, HeadBid, ChatBubbleBid, Now, FromFaceUpdateTime, FromFaceFile}),
                                                    %% 如果是好友的话,左下方提示
                                                    notice_below:send_private(ToConnPid, {FromRid, FromSrvId, FromName, FromCareer})
                                            end,
                                            role_trigger:async_fire(Role, #evt_friend_sns{}),
                                            ok;
                                        _ ->
                                            {ToRid, ToSrvId} = ToRoleId,
                                            role:pack_send(Role, 12721, {11, ToRid, ToSrvId, <<>>, 0, 0, 0, Len, SayMsg, 0, VipLev, Capacity, HeadBid, ChatBubbleBid, Now, 0, <<>>}),
                                            SendMsg = #say_msg{len = Len, msg = SayMsg, tick = Now},
                                            SaySend = #say_send{id = RoleId, name = FromName, lev = FromLev, career = FromCareer, face_id = FromFaceId, sex = FromSex, vip_lev = VipLev, capacity = Capacity, head_bid = HeadBid, chat_bubble = ChatBubbleBid, msg_list = [SendMsg], face_update_time = FromFaceUpdateTime, face_file = FromFaceFile},
                                            do_add_private_offine_msg(RoleId, ToRoleId, SaySend),
                                            role_trigger:async_fire(Role, #evt_friend_sns{}),
                                            ok
                                    end
                            end
                    end
            end
    end.

do_add_private_offine_msg({_, SId}, ToRoleId = {_, SId}, SaySend) ->
    say_mgr:info({add_private_offine_msg, ToRoleId, SaySend});
do_add_private_offine_msg(_RoleId, ToRoleId = {_, ToSId}, SaySend) ->
    cluster_lib:cast(ToSId, say_mgr, info, [{add_private_offine_msg, ToRoleId, SaySend}]).

do_del_private_offine_msg(RoleId = {_, SId}, ToRoleId = {_, SId}) ->
    say_mgr:info({del_private_offline_msg, ToRoleId, RoleId});
do_del_private_offine_msg(RoleId, ToRoleId = {_, ToSId}) ->
    cluster_lib:cast(ToSId, say_mgr, info, [{del_private_offline_msg, ToRoleId, RoleId}]).

%% @doc 检查等级限制
check_lev(Role = #role{lev = Lev}, #{to_lev := ToLev, to_vip_lev := ToVipLev}) when Lev < 30 ->
    case ToLev - 10 > Lev of
        false ->
            true;
            %% case ToLev - Lev > 5 of
            %%     false ->
            %%         true;
            %%     true ->
            %%         VipLev = vip:lev(Role),
            %%         case ToVipLev - VipLev >= 2 of
            %%             true ->
            %%                 {false, ?T("VIP等级低于对方2级，不允许发起私聊")};
            %%             _ ->
            %%                 true
            %%         end
            %% end;
        true ->
            {false, ?T("低于对方10级不允许私聊对方")}
    end;
check_lev(_Role, _ToLev) ->
    true.

get_target_info(Role, ToRoleId) ->
    case invite_code:get_bind_role(Role, ToRoleId) of 
        {ok, #invite_code_bind{lev = ToLev, vip = ToVipLev}} ->
            {ok, #{lev => ToLev, vip_lev => ToVipLev, type => invite_code}};
        _ ->
            case friend_lib:get_friend(Role, ToRoleId) of
                {ok, #friend_tmp{lev = ToLev, vip_lev = ToVipLev}} ->
                    {ok, #{lev => ToLev, vip_lev => ToVipLev, type => friend}};
                _ ->
                    {false, ?T("对方不是好友，不能私聊")}
            end 
    end.
