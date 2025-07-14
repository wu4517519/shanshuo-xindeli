%%----------------------------------------------------
%% ""英雄评论信息"
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(partner_comment).
-export([
    get_comment/4
    ,set_like/2
    ,publish_comment/3
    ,to_like_comment/4
]).
-include("common.hrl").
-include("role.hrl").
-include("partner.hrl").
-include("say.hrl").

%% @doc 请求指定英雄评论信息
-spec get_comment(pos_integer(), pos_integer(), pos_integer(), #role{}) -> tuple().
get_comment(Bid, Start, Num, Role = #role{partner_bag = #partner_bag{comment_likes = Lists}}) ->
    case partner_comment_mgr:get_comment(Bid, Start, Num) of
        {LikeNum, Comments} ->
            IsLike = case get_is_comment(Bid, Role) of
                {Bid, ?true, _, _} -> ?true;
                _ -> ?false
            end,
            PushComments = to_comment_p(Comments, Lists, []),
            {IsLike, LikeNum, PushComments};
        _ ->
            {0, 0, []}
    end.

to_comment_p([], _Lists, L) ->
    L;
to_comment_p([
    #partner_comment{
        comment_id = CommentId,
        name = Name,
        msg = Msg,
        like_num = LikeNum,
        no_like_num = N0LikeNum
    }|Comments], Lists, L) ->
    IsLike =
        case lists:keyfind(CommentId, 1, Lists) of
            false -> 2;
            {_, T} -> T
        end,
    P = #partner_comment_p{
        comment_id = CommentId,
        name = Name,
        msg = Msg,
        like_num = LikeNum,
        no_like_num = N0LikeNum,
        is_like = IsLike
    },
    to_comment_p(Comments, Lists, [P|L]).

%% @doc 设置英雄为喜欢
-spec set_like(pos_integer(), #role{}) -> {false, string()} | {ok, #role{}}.
set_like(PartnerBid, Role = #role{partner_bag = PB = #partner_bag{partner_had = HasList}}) ->
    case get_is_comment(PartnerBid, Role) of
        {_, ?true, _, _} ->
            {false, ?T("已经设置为喜欢")};
        {_, _, CommentNum, MaxStar} ->
            NewHasList = lists:keystore(PartnerBid, 1, HasList, {PartnerBid, ?true, CommentNum, MaxStar}),
            partner_comment_mgr:do_cast({set_like, PartnerBid}),
            {ok, Role#role{partner_bag = PB#partner_bag{partner_had = NewHasList}}};
        _ ->
            {false, ?T("没有该英雄, 不能设置为喜欢")}
    end.

%% @doc 评论英雄
-spec publish_comment(#role{}, pos_integer(), string()) -> {false, string()} | {ok, #role{}}.
publish_comment(Role, PartnerBid, Data) ->
    case check_can_comment(Role, PartnerBid) of
        {false, Msg} ->
            {false, Msg};
        {NRole = #role{partner_bag = PB = #partner_bag{partner_had = HasList}}, {PartnerBid, Likes, CommentNum, MaxStar}} ->
            Len = string_util:utf8_len(Data),
            case keyword:filter_return_keyword(Data) of
                {_NewMsg, [_|_]} ->
                    {false, ?T("评论存在敏感词, 不能发送")};
                {NewMsg, _} ->
                    case sys_env:get(sys_ban_rename, false) of
                        true ->
                            {false, ?T("功能维护中，暂时关闭，请谅解")};
                        _ ->
                            case say:do_check_speak([ad, banned, repeak], NRole, #{channel => ?say_channel_subtitle, len => Len, msg => Data}) of
                                {false, Reason} ->
                                    {false, Reason};
                                {false, Reason, _NRole} ->
                                    {false, Reason};
                                {send_self, _Reason, NRole} -> %% 只回发给自己
                                    ?ERR("~ts伙伴评论内容有问题,Reason:~ts  内容:~ts", [NRole#role.name, _Reason, Data]),
                                    notice:alert(?T("评论内容有问题")),
                                    {ok, NRole};
                                _ ->
                                    CommentData = to_comment_data(NRole, NewMsg, PartnerBid),
                                    partner_comment_mgr:do_cast({publish_comment, PartnerBid, CommentData}),
                                    {ok, NRole#role{partner_bag = PB#partner_bag{partner_had = lists:keystore(PartnerBid, 1, HasList, {PartnerBid, Likes, CommentNum+1, MaxStar})}}}
                            end
                    end
            end
    end.

%% @doc 评论点赞/点踩
-spec to_like_comment(#role{}, pos_integer(), pos_integer(), pos_integer()) -> {false, string()} | {ok, #role{}}.
to_like_comment(Role = #role{partner_bag = PB = #partner_bag{comment_likes = Lists}}, PartnerBid, CommentId, Type) ->
    case lists:keyfind(CommentId, 1, Lists) of
        false ->
            partner_comment_mgr:do_cast({to_like_comment, PartnerBid, CommentId, Type}),
            {ok, Role#role{partner_bag = PB#partner_bag{comment_likes = [{CommentId, Type}|Lists]}}};
        _ ->
            {false, ?T("已对该评论操作")}
    end.

%% @doc 格式转换为评论数据
to_comment_data(#role{id = {RId, SId}, name = Name, account = Account}, Data, PartnerBid) ->
    #partner_comment{name = Name, msg = Data, partner_id = PartnerBid, account = Account, post_time = date:unixtime(), rid = RId, sid = SId}.

%% @doc 判断能否评论
check_can_comment(Role = #role{partner_bag = PB = #partner_bag{partner_had = HasList, partner_list = PartnerList}}, PartnerBid) ->
    InitStar = case partner_data:get_base(PartnerBid) of
        #partner_base_data{init_star = InitStarT} -> InitStarT;
        _ -> 5
    end,
    case get_is_comment(PartnerBid, Role) of
        {PartnerBid, _, CommentNum, _} when CommentNum>1 ->
            {false, ?T("同个英雄最多可评论2次")};
        {PartnerBid, _Flag, _Num, MaxStar} when MaxStar =< InitStar andalso MaxStar < 6 ->
            {false, ?T("对英雄升星后才能评论")};
        {PartnerBid, Likes, CommentNum, MaxStar} ->
            {Role, {PartnerBid, Likes, CommentNum, MaxStar}};
        _ ->
            case lists:keyfind(PartnerBid, #partner.bid, PartnerList) of
                #partner{star = Star} when Star =< InitStar ->
                    {false, ?T("对英雄升星后才能评论")};
                #partner{star = Star} ->
                    ?ERR("拥有但未保存在已拥有中的英雄:~w", [{Role#role.id, PartnerBid}]),
                    NRole = Role#role{partner_bag = PB#partner_bag{partner_had = lists:keystore(PartnerBid, 1, HasList, {PartnerBid, 0, 0, Star})}},
                    {NRole, {PartnerBid, 0, 0, Star}};
                _ ->
                    {false, ?T("没有该英雄, 不能评论")}
            end
    end.

%% @doc 查找自身英雄评论数据
get_is_comment(Bid, #role{partner_bag = #partner_bag{partner_had = HasList}}) ->
    case lists:keyfind(Bid, 1, HasList) of
        {Bid, Flag, Num, MaxStar} -> {Bid, Flag, Num, MaxStar};
        _ -> {false, ?T("未激活该英雄")}
    end.
