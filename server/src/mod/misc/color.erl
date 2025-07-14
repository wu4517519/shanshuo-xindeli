%%----------------------------------------------------
%  文字着色
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(color).
-export([
    msg/2
    ,format/1
    ,string/2
    ,bin_join/3
    ,kf_name/2
]).
-include("common.hrl").
-include("role.hrl").
-include("item.hrl").
-include("partner.hrl").
-include("quest.hrl").

%% click=4 伙伴
kf_name({_, SrvId}, Name) -> util:fbin(<<"【S~w】~ts"/utf8>>, [game_lib:get_sid(SrvId), Name]);
kf_name(SrvId, Name) -> util:fbin(<<"【S~w】~ts"/utf8>>, [game_lib:get_sid(SrvId), Name]).

%% 信息格式化
-spec msg(bitstring(), list()) -> bitstring().
msg(F, A) -> util:fbin(F, do_msg(A, [])).
do_msg([], Rtn) -> lists:reverse(Rtn);
do_msg([I | T], Rtn) when is_tuple(I) ->
    do_msg(T, [format(I) | Rtn]);
do_msg([I | T], Rtn) ->
    do_msg(T, [I | Rtn]).

%% @doc 文字着色处理
-spec format(tuple()) -> bitstring().
format(L) when is_list(L) ->
    L1 = [format(I) || I <- L],
    bin_join(L1, <<", ">>, <<>>);
format({list, L}) ->
    format(L);
format(#role{id = {Rid, SrvId}, name = Name}) ->
    format({click, {?click_type_role, rumor_role, [Rid, Name, SrvId], list_to_binary(["[", Name, "]"])}});
format({name, {_, <<>>}, Name}) ->
    string(rumor_role, Name);
format({name, {_, <<"robot_1">>}, Name}) ->
    string(rumor_role, Name);
format({kf_name, {_, <<"robot_1">>}, Name}) ->
    string(rumor_role, Name);
format({is_kf_name, {Rid,SrvId}, Name}) ->
    case sys_lib:is_local(SrvId) of
        true -> format({name, {Rid, SrvId}, Name});
        _ -> format({kf_name, {Rid, SrvId}, Name})
    end;
format({name, {Rid, SrvId}, Name}) ->
    case get(is_kf) of
        true -> format({kf_name, {Rid, SrvId}, Name});
        _ -> format({click, {?click_type_role, rumor_role, [Rid, Name, SrvId], Name}})
    end;
format({kf_name, {Rid, SrvId}, Name}) ->
    Sid = game_lib:get_sid(SrvId),
    format({click, {?click_type_role, rumor_role, [Rid, Name, SrvId], list_to_binary([<<"[S"/utf8>>, ?i2l(Sid), "]", Name])}});
format({click,{Type,Color,Args,Str}}) ->
    list_to_binary(["<div click=", integer_to_list(Type), "|", string:join([util:to_list(I) || I <- Args], "|"), " fontcolor=", color(Color), ">", Str, "</div>"]);
format({href,{Type,Color,Args,Str}}) ->
    list_to_binary(["<div href=", integer_to_list(Type), "|", string:join([util:to_list(I) || I <- Args], "|"), " fontcolor=", color(Color), ">", Str, "</div>"]);
format({assets, AssetsCode}) when is_integer(AssetsCode) ->
    list_to_binary([<<"<assets=">>, ?i2b(AssetsCode), <<"/>">>]);
format({assets, AssetsAtom}) when is_atom(AssetsAtom) ->
    list_to_binary([<<"<assets=">>, ?i2b(item_data:assets_atom2code(AssetsAtom)), <<"/>">>]);
%% @doc 把物品名和物品数量染色
format({item_order, {Bid, Num}}) when is_integer(Bid) ->
    format({item_order, {Bid, 1, Num}});
format({item_order, {Bid, _Bind, Num}}) when ?item_is_assets(Bid) ->
    AssetsCode = case is_atom(Bid) of
                     true -> item_data:assets_atom2code(Bid);
                     _ -> Bid
                 end,
    list_to_binary([<<"<assets=">>, ?i2b(AssetsCode), <<"/>">>, ?i2b(Num)]);
format({item_order, {Bid, Bind, Num}}) ->
    format({item, {Bid, Bind, Num}});
format({item, {Bid, Num}}) when is_integer(Bid) ->
    format({item, {Bid, 1, Num}});
format({item, {Bid, _Bind, Num}}) when ?item_is_assets(Bid) ->
    AssetsCode = case is_atom(Bid) of
        true -> item_data:assets_atom2code(Bid);
        _ -> Bid
    end,
    list_to_binary([<<"<assets=">>, ?i2b(AssetsCode), <<"/>">>, ?i2b(Num)]);
format({item, {Bid, _Bind, 1}}) when is_integer(Bid) ->
    format({item, Bid});
format({item, {Bid, _Bind, Num}}) when is_integer(Bid) ->
    Color = color(item:attr(quality, Bid)),
    list_to_binary([<<"<div fontcolor=">>, Color, ">", item:attr(name, Bid), "</div>", string(green, ?T("x")), string(green, Num)]);
%% @doc 把物品名染色
format({item, Bid}) when is_integer(Bid) ->
    Color = color(item:attr(quality, Bid)),
    list_to_binary([<<"<div fontcolor=">>, Color, ">", item:attr(name, Bid), "</div>"]);
format({item, #item{base_id = Bid, quality = Quality, quantity = 1}}) ->
    Color = color(Quality),
    list_to_binary([<<"<div fontcolor=">>, Color, ">", item:attr(name, Bid), "</div>"]);
format({item, #item{base_id = Bid, quality = Quality, quantity = N}}) ->
    Color = color(Quality),
    list_to_binary([<<"<div fontcolor=">>, Color, ">", item:attr(name, Bid), "</div>", string(green, ?T("x")), string(green, N)]);
format({item, #item_base{quality = Quality, name = Name}}) ->
    Color = color(Quality),
    <<"<div fontcolor=", Color/binary, ">", Name/binary, "</div>">>;
format({partner_eqm, Bid, UniqId, SrvId}) ->
    #item_base{quality = Quality, name = ItemName} = item_data:get(Bid),
    Star = item_data:eqm_star(Bid),
    Color = color(Quality),
    format({click, {?click_type_eqm, Color, [UniqId, SrvId], list_to_binary(["[", util:format_ex(?T("~w星~s"), [Star, ItemName]), "]"])}});
format({partner_artiface, Quality, ItemName, UniqId, SrvId}) ->
    Color = color(Quality),
    format({click, {?click_type_artiface, Color, [UniqId, SrvId], list_to_binary(["[", util:format_ex(?T("~s"), [ItemName]), "]"])}});
format({partner_artifact, Quality, ItemName, UniqId, SrvId}) ->
    Offet = 1,                                  % +1 的目的是用于调整品质颜色
    Color = color(Quality + Offet),
    format({click, {?click_type_artifact, Color, [UniqId, SrvId], list_to_binary(["[", util:format_ex(?T("~s"), [ItemName]), "]"])}});
format({partner_halo, Quality, ItemName, UniqId, SrvId}) ->
    Color = color(Quality),
    format({click, {?click_type_halo, Color, [UniqId, SrvId], list_to_binary(["[", util:format_ex(?T("~s"), [ItemName]), "]"])}});
format({combat_replay, {Name, TargetName, ReplayId}}) ->
    format({click, {?click_type_combat_replay, orange, [ReplayId], list_to_binary(["[", Name, color:format({blue, <<" vs ">>}), TargetName, "]"])}});
format({combat_replay, {SrvId, Name, TargetName, ReplayId}}) ->
    format({click, {?click_type_combat_cluster_replay, orange, [SrvId, ReplayId], list_to_binary(["[", Name, color:format({blue, <<" vs ">>}), TargetName, "]"])}});
format({combat_replay, {ReplayId}}) ->
    format({click, {?click_type_combat_replay, orange, [ReplayId], list_to_binary(["[", ?T("点击查看"), "]"])}});
format({combat_replay_hall, {HallSrvId, SrvId, Name, TargetName, ReplayId, CombatType}}) ->
    format({click, {?click_type_combat_replay_hall, orange, [ReplayId, SrvId, CombatType, HallSrvId], list_to_binary(["[", Name, color:format({blue, <<" vs ">>}), TargetName, "]"])}});
format({string, {C,S}}) ->
    string(C, S);
format({string, C,S}) ->
    string(C, S);
format({role,Name}) ->
    string(rumor_role, Name);
format({string, S}) ->
    string(white, S);
format({time, {Color, {Hour, Minu, Sec}}}) ->
    string(Color, util:fbin("~ts:~ts:~ts", [format({time,Hour}), format({time,Minu}),format({time,Sec})]));
format({time, Time}) when is_integer(Time) ->
    case Time >= 10 of 
        true -> util:to_binary(Time);
        _ -> util:fbin(?T("0~w"), [Time]) 
    end;
format({binary, S}) ->
    util:to_binary(S);
format({partner, {Rid, SrvId}, #partner{id = PartnerId, bid = PartnerBid, star = Star}}) ->
    #partner_base_data{name = PartnerName} = partner_data:get_base(PartnerBid),
    format({partner, {PartnerBid, PartnerId, PartnerName, Rid, SrvId, Star, ?false}});
format({partner, {PartnerBid, PartnerId, PartnerName, Rid, SrvId, Star, IsAwake}}) ->
    #partner_base_data{rare_type = RareType} = partner_data:get_base(PartnerBid),
    Color = rare_type_color(RareType),
    format({click, {?click_type_partner, Color, [PartnerBid, Rid,SrvId, Star, IsAwake, PartnerId], list_to_binary(["[", PartnerName, "]"])}});
format({partner, #partner_base_data{name = PartnerName, rare_type = RareType}}) ->
    Color = rare_type_color(RareType),
    string(Color, PartnerName);
format({partner, {RareType, PartnerName}}) ->
    Color = rare_type_color(RareType),
    string(Color, PartnerName);
format({share_partner, {PartnerBid, ShareId}}) ->
    #partner_base_data{name = PartnerName, rare_type = RareType} = partner_data:get_base(PartnerBid),
    Color = rare_type_color(RareType),
    format({click, {?click_type_share_partner, Color, [PartnerBid, ShareId], list_to_binary(["[", PartnerName, "]"])}});
format({share_badges, {Id, ShareId}}) ->
    {Name, Quality} = room_feat_data:get_badges_name(Id),
    Color = color(Quality),
    format({click, {?click_type_room_share_badges, Color, [Id, ShareId], list_to_binary(["[", Name, "]"])}});
format({share_room_feat, {Id, ShareId}}) ->
    #quest_data{name = Name} = room_feat_data:get(Id),
    Color = color_data:get(orange),
    format({click, {?click_type_room_share_feat, Color, [Id, ShareId], list_to_binary(["[", Name, "]"])}});
format({share_room_honor, {Point, ShareId}}) ->
    Name = room_feat_data:get_honor_name(Point),
    Color = color_data:get(orange),
    format({click, {?click_type_room_share_honor, Color, [ShareId], list_to_binary(["[", Name, "]"])}});
format({share_room_grow, {ShareId}}) ->
    Color = color_data:get(orange),
    format({click, {?click_type_room_share_grow, Color, [ShareId], list_to_binary(["[", ?T("点击查看"), "]"])}});
format({share_item, {RoleId, ShareId, #item{base_id = Bid, quality = Quality, quantity = Quantity}}}) ->
    #item_base{name = Name} = item_data:get(Bid),
    Color = color(Quality),
    format({click, {?click_type_share_item, Color, [RoleId, ShareId], list_to_binary(["[", Name, "]", util:format_ex(?T("x~w"), [Quantity])])}});
format({feat, {FeatId,OwnerName}}) ->
    #quest_data{name = FeatName} = feat_data:get(FeatId),
    Color = color(?color_blue),
    format({click, {?click_type_feat, Color, [FeatId,OwnerName], list_to_binary(["[", util:format_ex(?T("成就-~s"), [FeatName]), "]"])}});
format({arena_elite_share, {Period, ShareId, Sid}}) ->
    Color = color(?color_blue),
    format({click, {?click_type_arena_elite_share, Color, [Period, ShareId, Sid], list_to_binary(["[", ?T("点击查看"), "]"])}});
format({Atom, S}) when is_binary(S) ->
    string(Atom, S);
format({Atom, S}) when is_integer(S) ->
    string(Atom, S);
format({item_order, L}) when is_list(L) ->
    L1 = [format({item_order,I}) || I <- L],
    bin_join(L1, <<", ">>, <<>>);
format({Atom, L}) when is_atom(Atom) andalso is_list(L) ->
    L1 = [format({Atom,I}) || I <- L],
    bin_join(L1, <<", ">>, <<>>);
format(_Data) ->
    ?ERR("错误文字上色格式:~w", [_Data]),
    <<>>.

%% @doc 染色格式
string(C, S) ->
    Color = color(C),
    Bin = util:to_binary(S),
    <<"<div fontcolor=", Color/binary, ">", Bin/binary, "</div>">>.

%% 物品色码
color(?color_white) -> color_data:get(white);
color(?color_green) -> color_data:get(green);
color(?color_blue) -> color_data:get(blue);
color(?color_purple) -> color_data:get(purple);
color(?color_orange) -> color_data:get(orange);
color(?color_red) -> color_data:get(red);
color(N) when is_integer(N) -> color_data:get(white);
color(A) -> color_data:get(A).

%% @doc 伙伴稀有度颜色
rare_type_color(_) -> orange.

%% @doc 二进制连接
bin_join([], _Split, Bin) -> Bin;
bin_join([I | T], Split, <<>>) ->
    bin_join(T, Split, I);
bin_join([I | T], Split, Bin) ->
    bin_join(T, Split, <<Bin/binary,Split/binary,I/binary>>).
