%%----------------------------------------------------
%% 皮肤
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(partner_skin).
-export([
    login/1
    ,get_info/1
    ,get_skin/2
    ,get_use_skin/2
    ,get_use_skin_by_bid/2
    ,add_skin/4
    ,use_skin/3
    ,apply_time_out/2
    ,apply_send_mail/2
    ,calc_attr/2
    ,del_skin/2
    ,has_skin/2
    ,gm_time_out/2
]).
-include("common.hrl").
-include("role.hrl").
-include("partner.hrl").
-include("timer.hrl").
-include("log.hrl").
-include("gain.hrl").
-include("var.hrl").
-include("trigger.hrl").

%% @doc GM命令 皮肤过期
-spec gm_time_out(#role{}, pos_integer()) -> #role{}.
gm_time_out(Role = #role{partner_bag = PB = #partner_bag{partner_list = PL, partner_skins = Skins}}, SkinId) ->
    case get_skin(Role, SkinId) of
        #partner_skin{} ->
            NewSkins = lists:keydelete(SkinId, #partner_skin.id, Skins),
            Fun = fun(P = #partner{use_skin = UseSkin}, {Acc, Acc2}) ->
                case UseSkin == SkinId of
                    true ->
                        NewP = P#partner{use_skin = 0},
                        {[NewP | Acc], [NewP | Acc2]};
                    _ -> {[P | Acc], Acc2}
                end
                  end,
            {NewPL, RefPL} = lists:foldl(Fun, {[], []}, PL),
            NewRole = Role#role{partner_bag = PB#partner_bag{partner_list = NewPL, partner_skins = NewSkins}},
            NRole = partner_lib:ref_partner_by_type(NewRole, [0], []),
            NewRole2 = role_looks:del_activate(NRole, partner_skin_data:get_looks_id(SkinId)),
            NewRole3 = #role{partner_bag = #partner_bag{partner_list = PL2}} = role_face:del_face(NewRole2, partner_skin_data:get_face_id(SkinId)),
            get_info(NewRole3),
            arena_elite_mirror:update_mirror(NewRole3),
            Fun2 = fun(#partner{id = IdT}, Acc) ->
                case lists:keyfind(IdT, #partner.id, PL2) of
                    PT = #partner{} -> [PT | Acc];
                    _ -> Acc
                end
            end,
            NewRefPL = lists:foldl(Fun2, [], RefPL),
            partner:push_all_partner_list(NewRole3, NewRefPL),
            NewRole3;
        _ ->
            Role
    end.

%% @doc 登陆处理
login(Role) ->
    NRole = set_timer(Role),
    {ok, day_log(NRole)}.

%% 每天日志上报
day_log(Role = #role{partner_bag = #partner_bag{partner_skins = Skins = [_ | _]}}) ->
    case var:get_var(Role, day, ?var_day_partner_skins_log, 0) of 
        0 ->
            [do_day_log(Skin, Role) || Skin = #partner_skin{end_time = 0} <- Skins],
            var:set_var(Role, day, ?var_day_partner_skins_log, 1);
        _ ->
            Role 
    end;
day_log(Role) ->
    Role.

do_day_log(#partner_skin{id = SkinId}, Role) ->
    Msg = util:fbin("~w:~ts", [SkinId, partner_skin_data:get_name(SkinId)]),
    log:save(custom, {Role, <<"玩家拥有皮肤"/utf8>>, [{msg, Msg}]});
do_day_log(_, _Role) -> ok.

set_timer(Role = #role{partner_bag = #partner_bag{partner_skins = Skins}}) ->
    set_timer(Role, Skins).
set_timer(Role, []) -> Role;
set_timer(Role, [Skin | Skins]) ->
    NewRole = set_timer(Role, Skin),
    set_timer(NewRole, Skins);
set_timer(Role, #partner_skin{end_time = 0}) -> Role;
set_timer(Role, #partner_skin{id = SkinId, end_time = EndTime, ext = Ext}) ->
    case lists:keyfind(?partner_skin_ext_is_send, 1, Ext) of
        {_, ?true} ->
            DiffTime = max(1, EndTime - date:unixtime()),
            role_timer:set(#timer{id = {partner_skin_timer, SkinId}, timeout = DiffTime * 1000, times = 1, m = ?MODULE, f = apply_time_out, a = [SkinId]}, Role);
        _ ->
            DiffTime = max(1, EndTime - date:unixtime()),
            Role1 = role_timer:set(#timer{id = {partner_skin_timer, SkinId}, timeout = DiffTime * 1000, times = 1, m = ?MODULE, f = apply_time_out, a = [SkinId]}, Role),
            DiffTime2 = max(1, EndTime - date:unixtime() - ?day_s),
            role_timer:set(#timer{id = {partner_skin_send_timer, SkinId}, timeout = DiffTime2 * 1000, times = 1, m = ?MODULE, f = apply_send_mail, a = [SkinId]}, Role1)
    end.

%% @doc 获取已激活皮肤信息
get_info(#role{partner_bag = #partner_bag{partner_skins = Skins}}) ->
    sys_conn:pack_send(11020, {Skins}),
    ok.

%% @doc 获取皮肤属性加成
calc_attr(#role{partner_bag = #partner_bag{partner_skins = Skins}}, PartnerId) ->
    PSkins = partner_skin_data:get_skins_by_partner_id(PartnerId),
    lists:flatten([partner_skin_data:get_attr(SkinId) || SkinId <- PSkins, lists:keymember(SkinId, #partner_skin.id, Skins)]).


%% @doc 皮肤过期处理
apply_time_out(Role = #role{partner_bag = PB = #partner_bag{partner_list = PL, partner_skins = Skins}}, SkinId) ->
    Now = date:unixtime(),
    case get_skin(Role, SkinId) of
        #partner_skin{end_time = EndTime} when EndTime =< Now andalso EndTime > 0 ->
            NewSkins = lists:keydelete(SkinId, #partner_skin.id, Skins),
            Fun = fun(P = #partner{use_skin = UseSkin}, {Acc, Acc2}) ->
                case UseSkin == SkinId of
                    true ->
                        NewP = P#partner{use_skin = 0},
                        {[NewP | Acc], [NewP | Acc2]};
                    _ -> {[P | Acc], Acc2}
                end
                  end,
            {NewPL, RefPL} = lists:foldl(Fun, {[], []}, PL),
            NewRole = Role#role{partner_bag = PB#partner_bag{partner_list = NewPL, partner_skins = NewSkins}},
            NRole = partner_lib:ref_partner_by_type(NewRole, [0], []),
            NewRole2 = role_looks:del_activate(NRole, partner_skin_data:get_looks_id(SkinId)),
            NRole3 = #role{partner_bag = #partner_bag{partner_list = PL2}} = role_face:del_face(NewRole2, partner_skin_data:get_face_id(SkinId)),
            NewRole3 = cystal_resonate:fire(NRole3),
            get_info(NewRole3),
            arena_elite_mirror:update_mirror(NewRole3),
            Fun2 = fun(#partner{id = IdT}, Acc) ->
                    case lists:keyfind(IdT, #partner.id, PL2) of
                        PT = #partner{} -> [PT | Acc];
                        _ -> Acc
                    end;
                (_, Acc) -> Acc
            end,
            NewRefPL = lists:foldl(Fun2, [], RefPL),
            partner:push_all_partner_list(NewRole3, NewRefPL),
            {ok, NewRole3};
        _ ->
            {ok, Role}
    end.

%% @doc 皮肤发生过期提醒邮件
apply_send_mail(Role, SkinId) ->
    Now = date:unixtime(),
    case get_skin(Role, SkinId) of
        Skin = #partner_skin{end_time = EndTime, ext = Ext} when EndTime =< Now + ?day_s andalso EndTime > 0 ->
            PartnerBid = partner_skin_data:get_skin_owner_id(SkinId),
            #partner_base_data{name = Name} = partner_data:get_base(PartnerBid),
            Content = color:msg(?T("您的英雄~ts的皮肤即将过期，过期后已设置的形象及属性加成将会被取消，请及时前往皮肤商城兑换！"), [{blue, Name}]),
            TimeOut =  Now + ?day_s,
            Mail = {?T("英雄皮肤即将过期"), Content, [], [],  ?T("英雄皮肤即将过期"), TimeOut},
            {ok, NRole} = mail:add(Role, Mail),
            NewSkin = Skin#partner_skin{ext = lists:keystore(?partner_skin_ext_is_send, 1, Ext, {?partner_skin_ext_is_send, ?true})},
            NewRole = set_skin(NRole, NewSkin),
            {ok, NewRole};
        _ ->
            {ok, Role}
    end.

%% @doc 获取伙伴使用的皮肤
-spec get_use_skin(#role{}, pos_integer()) -> #partner_skin{} | false.
get_use_skin_by_bid(#role{partner_bag = #partner_bag{partner_list = L}}, Id) ->
    case [UseSkin || #partner{bid = Bid, use_skin = UseSkin} <- L, Bid == Id, UseSkin > 0] of
        [UseSkinId|_] -> UseSkinId;
        _ -> 0
    end.
get_use_skin(Role, Id) ->
    case partner_lib:get_partner(Role, Id) of
        #partner{use_skin = UseSkin} -> UseSkin;
        _ -> 0
    end.

%% @doc 是否拥有拥挤皮肤
-spec has_skin(#role{}, pos_integer()) -> #partner_skin{} | false.
has_skin(_Role, []) -> false;
has_skin(Role, [Id | Ids]) ->
    case has_skin(Role, Id) of
        true -> true;
        _ -> has_skin(Role, Ids)
    end;
has_skin(#role{partner_bag = #partner_bag{partner_skins = Skins}}, Id) ->
    case lists:keyfind(Id, #partner_skin.id, Skins) of
        #partner_skin{end_time = EndTime} when EndTime == 0 -> true;
        _ -> false
    end.

%% @doc 获取一个皮肤数据
-spec get_skin(#role{}, pos_integer()) -> #partner_skin{} | false.
get_skin(#role{partner_bag = #partner_bag{partner_skins = Skins}}, Id) ->
    case lists:keyfind(Id, #partner_skin.id, Skins) of
        Skin = #partner_skin{} -> Skin;
        _ -> false
    end.

set_skin(Role = #role{partner_bag = PB = #partner_bag{partner_skins = Skins}}, Skin = #partner_skin{id = SkinId}) ->
    NewSkins = lists:keystore(SkinId, #partner_skin.id, Skins, Skin),
    NewPb = PB#partner_bag{partner_skins = NewSkins},
    Role#role{partner_bag = NewPb}.

%% @doc 皮肤激活
-spec add_skin(#role{}, pos_integer(), pos_integer(), list()) -> {ok, #role{}} | {false, binary()}.
add_skin(Role = #role{partner_bag = #partner_bag{partner_list = L}}, BaseId, TimeOut, Award) ->
    case partner_skin_data:get_skin_owner_id(BaseId) of
        OwnerId when is_integer(OwnerId) ->
            case [P || P = #partner{bid = Bid} <-L, Bid == OwnerId] of
                [_|_] ->
                    do_make_skin(Role, BaseId, TimeOut, Award);
                _ -> {false, ?T("使用失败，暂无该英雄")}
            end;
        _ ->
            {false, ?T("参数错误，激活皮肤失败")}
    end.
do_make_skin(Role = #role{partner_bag = PB = #partner_bag{partner_skins = Skins}}, BaseId, TimeOut, Award) ->
    case lists:keyfind(BaseId, #partner_skin.id, Skins) of
        P = #partner_skin{end_time = 0, ext = Ext} ->
            Gain = format:val_to_gain(Award, partner_skin_add),
            case role_gain:do_notice(Role, Gain) of
                {ok, NRole} ->
                    log:log_gain(Gain, Role, NRole, ?log_partner_skin, util:fbin("已获得永久皮肤,转换为对应道具:~w", [BaseId])),
%%                    notice:alert(?T("已永久拥有，自动转换为皮肤碎片")),
                    {ok, NRole};
                {false, #gain{msg = Msg}} ->
                    {false, Msg}
            end;
        P = #partner_skin{end_time = EndTime, ext = Ext} ->
            NewEndTime = util:if_true(TimeOut == 0, 0, EndTime + TimeOut),
            NewExt = lists:keydelete(?partner_skin_ext_is_send, 1, Ext),
            NewSkins = lists:keystore(BaseId, #partner_skin.id, Skins, P#partner_skin{end_time = NewEndTime, ext = NewExt}),
            NewRole = Role#role{partner_bag = PB#partner_bag{partner_skins = NewSkins}},
            NewRole2 = set_timer(NewRole, NewSkins),
            get_info(NewRole2),
            Day = (TimeOut + 10) div ?day_s,
            case TimeOut == 0 of
                false ->
                    notice:alert(util:fbin(?T("皮肤持续时间延长~w天"), [Day]));
                _ ->
                    notice:alert(?T("已永久获得该皮肤"))
            end,
            NewRole3 = role_trigger:fire(#evt_skin{}, NewRole2),
            {ok, NewRole3};
        _ ->
            Skin =
                case TimeOut of
                    0 -> #partner_skin{id = BaseId, end_time = 0};
                    TimeOut when is_integer(TimeOut) andalso TimeOut > 0 ->
                        #partner_skin{id = BaseId, end_time = date:unixtime() + TimeOut}
                end,
            NewSkins = [Skin | Skins],
            NewRoleT = Role#role{partner_bag = PB#partner_bag{partner_skins = NewSkins}},
            NewRole = set_timer(NewRoleT, NewSkins),

            NewRole2 = role_looks:activate(NewRole),
            NewRole3 = role_face:add_face(NewRole2, partner_skin_data:get_face_id(BaseId)),


            notice:alert(?T("成功激活皮肤")),
            get_info(NewRole3),
            NewRole4 = role_trigger:fire(#evt_skin{}, NewRole3),
            auto_use(NewRole4, BaseId)
    end.

auto_use(Role = #role{partner_bag = #partner_bag{partner_list = L}}, SkinId) ->
    case partner_skin_data:get_skin_owner_id(SkinId) of
        PartnerBid when is_integer(PartnerBid) ->
            case [P || P = #partner{bid = PartnerBidT} <- L, PartnerBidT == PartnerBid] of
                L2 = [_|_] ->
                    [#partner{id = PartnerId} | _] = lists:reverse(lists:keysort(#partner.power, L2)),
                    case use_skin(Role, PartnerId, SkinId) of
                        {ok, NRole} -> {ok, NRole};
                        _ -> {ok, Role}
                    end;
                _ -> {ok, Role}
            end;
        _ ->
            {ok, Role}
    end.

%% @doc 皮肤使用
-spec use_skin(#role{}, pos_integer(), pos_integer()) -> {ok, #role{}} | {false, binary()}.
use_skin(Role = #role{partner_bag = PB = #partner_bag{partner_list = PL}}, Id, SkinId) ->
    case check_use(Role, Id, SkinId) of
        {false, Msg} -> {false, Msg};
        {ok, P} ->
            NewP = P#partner{use_skin = SkinId},
            NewP2 = partner_lib:calc_attr(Role, NewP),
            NRole1 = Role#role{partner_bag = PB#partner_bag{partner_list = lists:keystore(Id, #partner.id, PL, NewP)}},
            partner:push_ref_partner(NRole1, NewP2),
            NRole = cystal_resonate:fire(NRole1),
            arena_elite_mirror:update_mirror(NRole),
            {ok, NRole}
    end.
check_use(Role = #role{partner_bag = #partner_bag{partner_skins = Skins}}, Id, SkinId) ->
    case partner_lib:get_partner(Role, Id) of
        P = #partner{} when SkinId == 0 ->
            {ok, P};
        P = #partner{bid = PartnerBid} ->
            case lists:keyfind(SkinId, #partner_skin.id, Skins) of
                #partner_skin{} ->
                    case partner_skin_data:get_skin_owner_id(SkinId) of
                        PartnerBid ->
                            {ok, P};
                        _ ->
                            {false, ?T("该皮肤不能使用")}
                    end;
                _ ->
                    {false, ?T("未激活该皮肤")}
            end;
        _ ->
            {false, ?T("找不到该伙伴")}
    end.

%% @doc  删除一个皮肤
-spec del_skin(#role{}, pos_integer()) -> {ok, #role{}}.
del_skin(Role = #role{partner_bag = PB = #partner_bag{partner_list = PL, partner_skins = Skins}}, SkinId) ->
    NewSkins = lists:keydelete(SkinId, #partner_skin.id, Skins),
    Fun = fun(P = #partner{use_skin = UseSkin}, {Acc, Acc2}) ->
        case UseSkin == SkinId of
            true ->
                NewP = P#partner{use_skin = 0},
                {[NewP | Acc], [NewP | Acc2]};
            _ -> {[P | Acc], Acc2}
        end
          end,
    {NewPL, RefPL} = lists:foldl(Fun, {[], []}, PL),
    NewRole = Role#role{partner_bag = PB#partner_bag{partner_list = NewPL, partner_skins = NewSkins}},
    NRole = partner_lib:ref_partner_by_type(NewRole, [0], []),
    NewRole2 = role_looks:del_activate(NRole, partner_skin_data:get_looks_id(SkinId)),
    NewRole3 = #role{partner_bag = #partner_bag{partner_list = PL2}} = role_face:del_face(NewRole2, partner_skin_data:get_face_id(SkinId)),
    get_info(NewRole3),
    arena_elite_mirror:update_mirror(NewRole3),
    Fun2 = fun(#partner{id = IdT}, Acc) ->
        case lists:keyfind(IdT, #partner.id, PL2) of
            PT = #partner{} -> [PT | Acc];
            _ -> Acc
        end;
        (_, Acc) -> Acc
           end,
    NewRefPL = lists:foldl(Fun2, [], RefPL),
    partner:push_all_partner_list(NewRole3, NewRefPL),
    {ok, NewRole3}.
