%%----------------------------------------------------
%% 英雄分享
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(partner_share).
-export([
    share/3
    ,look_share/2
    ,to_share_data/2
]).
-include("common.hrl").
-include("role.hrl").
-include("partner.hrl").
-include("say.hrl").
-include("star.hrl").
-include("hallows.hrl").

%% 英雄分享
-spec share(#role{}, pos_integer(), pos_integer()) -> ok.
share(Role = #role{lev = Lev}, Id, Channel) ->
    case Lev >= 10 of
        false -> {false, ?T("等级不足10级")};
        _ ->
            case role_misc:check_cd(partner_share, 10000) of
                true ->
                    case partner_lib:get_partner(Role, Id) of
                        P = #partner{bid = Bid} ->
                            ShareData = to_share_data(Role, P),
                            ShareId = say_mgr:add_cache(ShareData),
                            Msg = util:format_ex(?T("大家看看我这个~s如何？点击英雄名查看"),
                                [color:format({share_partner, {Bid, ShareId}})]),
                            case say:speak(Role, #{from => sys, channel => Channel, len => 0, msg => Msg}) of
                                {false, Msg1} -> {false, Msg1};
                                {false, Msg2, _} -> {false, Msg2};
                                _ -> ok
                            end;
                        _ ->
                            {false, ?T("找不到该英雄")}
                    end;
                _ ->
                    {false, ?T("分享过于频繁...")}
            end
    end.

%% 查看分享的英雄信息
-spec look_share(binary(), pos_integer()) -> ok.
look_share(SrvId, Id) ->
    case cluster_lib:call(SrvId, say_mgr, get_cache, [Id]) of
        {ok, {_, _, _, _, _, _, _}} ->  %% 热更兼容
            notice:alert(?T("分享已过期")),
            ok;
        {ok, Data} ->
            role:pack_send(11062, Data);
        _ ->
            notice:alert(?T("分享已过期")),
            ok
    end.

to_share_data(Role = #role{id = Id}, P = #partner{}) ->
    {PartnerBase, BaseAttr, GroupAttr, PushEqm, Artifacts, DowerSkill, HolyEqm} = partner:to_partner_info_share_p(P),
    ExtData = role_view:to_attr_ext_data([guild_skill, halidom, resonate_lev, guild_break_attr, guild_break_skill], Role, P, []),
    {PartnerBase, BaseAttr, GroupAttr, PushEqm, Artifacts, DowerSkill, ExtData, HolyEqm, Id};
to_share_data(Role = #role_robot{id = Id}, P = #partner{}) ->
    {PartnerBase, BaseAttr, GroupAttr, PushEqm, Artifacts, DowerSkill, HolyEqm} = partner:to_partner_info_share_p(P),
    ExtData = role_view:to_attr_ext_data([guild_skill, halidom, resonate_lev, guild_break_attr, guild_break_skill], Role, P, []),
    {PartnerBase, BaseAttr, GroupAttr, PushEqm, Artifacts, DowerSkill, ExtData, HolyEqm, Id}.
