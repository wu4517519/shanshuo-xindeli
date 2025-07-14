%%----------------------------------------------------
%%  "英雄"
%%
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(partner_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").
-include("partner.hrl").
-include("item.hrl").
-include("var.hrl").

%% 请求全部英雄信息
handle(11000, {}, Role) ->
    partner:push_all_partner(Role),
    ok;

%% 英雄升级
handle(11003, {PartnerId}, Role) ->
    case partner:partner_lev_up(Role, PartnerId) of
        {false, Reason} ->
            {reply, {?false, Reason}};
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole}
    end;

%% 英雄突破
handle(11004, {PartnerId}, Role) ->
    role:send_buff_begin(),
    case partner:partner_break(Role, PartnerId) of
        {false, Reason} ->
            role:send_buff_clean(),
            {reply, {?false, Reason}};
        {ok, NRole} ->
            role:send_buff_flush(),
            {reply, {?true, <<>>}, NRole}
    end;

%% 英雄升星
handle(11005, {PartnerId, Expend1, Expend2, ItemExpend}, Role) ->
    case partner:partner_star(Role, PartnerId, Expend1, Expend2, ItemExpend) of
        {false, Reason} ->
            {reply, {?false, Reason}};
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole}
    end;

%% 碎片合成
handle(11008, {Bid, Num}, Role) ->
    role:send_buff_begin(),
    case partner:partner_compound(Role, Bid, Num) of
        {false, Msg} ->
            role:send_buff_clean(),
            {reply, {?false, Msg, []}};
        {ok, NRole, Partners} ->
            role:send_buff_flush(),
            {reply, {?true, <<>>, Partners}, NRole}
    end;

%% 增加英雄保存上限
handle(11009, {}, Role) ->
    case partner:add_max(Role) of
        {false, Msg} ->
            {reply, {?false, Msg, 0, 0}};
        {ok, NRole, Num, BuyNum} ->
            {reply, {?true, ?T("扩容成功"), Num, BuyNum}, NRole}
    end;


%% 英雄穿戴装备
handle(11010, {PartnerId, ItemId}, Role) ->
    role:send_buff_begin(),
    case partner_eqm:dress_eqm(Role, PartnerId, ItemId) of
        {false, Reason} ->
            role:send_buff_clean(),
            {reply, {?false, Reason}};
        {ok, NRole} ->
            role:send_buff_flush(),
            {reply, {?true, <<>>}, NRole}
    end;

%% 英雄卸下装备
handle(11011, {PartnerId, PosId}, Role) ->
    case partner_eqm:drop_eqm(Role, PartnerId, PosId) of
        {false, Reason} ->
            {reply, {?false, Reason}};
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole}
    end;

%% 精炼装备
handle(11013, {PartnerId, ItemId}, Role) ->
    case partner_lib:check_open(enchant, Role) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        _ ->
            role:send_buff_begin(),
            case partner_eqm:enchant_eqm(Role, PartnerId, ItemId) of
                {false, Reason} ->
                    role:send_buff_clean(),
                    {reply, {?false, Reason}};
                {ok, NRole} ->
                    role:send_buff_flush(),
                    {reply, {?true, <<>>}, NRole}
            end
    end;

%% 一键精炼装备
handle(11014, {PartnerId, Count}, Role) ->
    case partner_lib:check_open(enchant, Role) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        _ ->
            role:send_buff_begin(),
            case partner_eqm:auto_enchant_eqm(Role, PartnerId, Count) of
                {false, Reason} ->
                    role:send_buff_clean(),
                    {reply, {?false, Reason}};
                {ok, NRole} ->
                    role:send_buff_flush(),
                    {reply, {?true, <<>>}, NRole}
            end
    end;

%% 锁定英雄
handle(11015, {PartnerId, Type}, Role) ->
    case partner:lock(Role, PartnerId, ?partner_lock_type_1, Type) of
        {false, Msg} ->
            {reply, {?false, Msg, PartnerId, Type}};
        {ok, NRole} when Type == ?true ->
            {reply, {?true, ?T("锁定成功"), PartnerId, Type}, NRole};
        {ok, NRole} when Type == ?false ->
            {reply, {?true, ?T("解锁成功"), PartnerId, Type}, NRole}
    end;

%% 英雄下一阶属性
handle(11016, {PartnerId}, Role) ->
    Attr = partner:next_attr(Role, PartnerId),
    {reply, {Attr}};

%% 使用皮肤
handle(11019, {PartnerId, SkinId}, Role) ->
    case partner_skin:use_skin(Role, PartnerId, SkinId) of
        {false, Msg} ->
            {reply, {?false, Msg, PartnerId}};
        {ok, NRole}  ->
            {reply, {?true, <<>>, PartnerId}, NRole}
    end;

%% 已激活的皮肤信息
handle(11020, {}, Role) ->
    partner_skin:get_info(Role),
    ok;

handle(11025, {}, Role) ->
    partner:push_all_partner2(Role),
    ok;

handle(11026, {Ids}, Role) ->
    partner:push_all_partner_attr(Role, Ids),
    ok;

%% 穿戴神器
handle(11030, {PartnerId, PosId, ArtifactId, Type}, Role) when Type == ?true ->
    case partner_artifact:dress(Role, PartnerId, PosId, ArtifactId) of
        {false, Reason} ->
            {reply, {?false, Reason, PartnerId}};
        {ok, NRole} ->
            {reply, {?true, <<>>, PartnerId}, NRole}
    end;

%% 卸下神器
handle(11030, {PartnerId, PosId, _ArtifactId, _}, Role) ->
    case partner_artifact:drop(Role, PartnerId, PosId) of
        {false, Reason} ->
            {reply, {?false, Reason, PartnerId}};
        {ok, NRole} ->
            {reply, {?true, <<>>, PartnerId}, NRole}
    end;

%% 神器升星
handle(11032, {PartnerId, Id, Expends}, Role) ->
    case partner_artifact:artifact_star_up(Role, PartnerId, Id, Expends) of
        {false, Reason} ->
            {reply, {?false, Reason}};
        {ok, NRole} ->
            {reply, {?true, ?T("升星成功")}, NRole}
    end;

%% 神器重置
handle(11033, {PartnerId, Id, _Locks, LuckItemId}, Role) ->
    put(partner_artifact_lucky_item_id, LuckItemId),
    case partner_artifact:artifact_ref(PartnerId, Role, Id, LuckItemId) of
        {false, Reason} ->
            erase(partner_artifact_lucky_item_id),
            {reply, {?false, Reason, LuckItemId}};
        {ok, NRole} ->
            erase(partner_artifact_lucky_item_id),
            {reply, {?true, ?T("重铸成功"), LuckItemId}, NRole}
    end;

%% 神器保存重置技能
handle(11034, {PartnerId, Id, Type}, Role) ->
    case partner_artifact:artifact_ref_save(Role, PartnerId, Id, Type) of
        {false, Reason} ->
            {reply, {?false, Reason}};
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole}
    end;

%% 神器分解
handle(11035, {Id}, Role) ->
    case partner_artifact:artifact_decompound(Role, Id) of
        {false, Reason} ->
            {reply, {?false, Reason}};
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole}
    end;

%% 神器合成
handle(11036, {ItemId, ExpendIds}, Role) ->
    case partner_artifact:artifact_compound(Role, ItemId, ExpendIds) of
        {false, Reason} ->
            {reply, {?false, Reason, ?false}};
        {ok, NRole, true} ->
            {reply, {?true, ?T("合成成功"), ?true}, NRole};
        {ok, NRole, false} ->
            {reply, {?true, ?T("合成失败"), ?false}, NRole}
    end;

%% 神器祝福值
handle(11037, {}, Role) ->
    partner_artifact:artifact_compound_lucky(Role),
    ok;

%% 神器祝福值奖励
handle(11038, {}, Role) ->
    case partner_artifact:artifact_compound_lucky_award(Role) of
        {false, Reason} ->
            {reply, {?false, Reason}};
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole}
    end;

%% 请求曾经拥有的全部英雄
handle(11040, {}, Role = #role{partner_bag = #partner_bag{partner_had = HasList, partner_star_lev = Lev}}) ->
%%    {reply, {[{Id, Star}|| {Id, _, _, Star} <- HasList] -- List, partner_lib:get_star(Role), Lev, List}};
    {reply, {[{Id, Star}|| {Id, _, _, Star} <- HasList], partner_lib:get_star(Role), Lev, []}};

%% 请求指定英雄评论信息
handle(11041, {PartnerBid, Start, Num}, Role) ->
    case role_misc:check_cd(partner_comment) of
        false ->
            ok;
        _ ->
            {reply, partner_comment:get_comment(PartnerBid, Start, Num, Role)}
    end;

%% 设置为喜欢英雄
handle(11042, {PartnerBid}, Role) ->
    case role_misc:check_cd(partner_comment) of
        false ->
            {reply, {?false, ?T("操作太快")}};
        _ ->
            case partner_comment:set_like(PartnerBid, Role) of
                {false, Msg} ->
                    {reply, {?false, Msg}};
                {ok, NRole} ->
                    {reply, {?true, ?T("设置成功")}, NRole}
            end
    end;

%% 发表评论
handle(11043, {PartnerBid, Comment}, Role) ->
    case role_misc:check_cd(partner_comment_do, 3000) of
        false ->
            {reply, {?false, ?T("操作速度太快")}};
        _ ->
            case string_util:utf8_len(Comment) > 40  of
                true -> {reply, {?false, ?T("发表评论过长")}};
                false ->
                    case string_util:utf8_len(Comment) < 1  of
                        true ->
                            {reply, {?false, ?T("发表评论不能为空")}};
                        _ ->
                            case partner_comment:publish_comment(Role, PartnerBid, keyword:filter(Comment)) of
                                {false, Msg} ->
                                    {reply, {?false, Msg}};
                                {ok, NRole} ->
                                    {reply, {?true, ?T("评论发表成功")}, NRole}
                            end
                    end
            end
    end;

%% 点赞
handle(11044, {PartnerBid, CommentId, Type}, Role) ->
    case role_misc:check_cd(partner_comment) of
        false ->
            {reply, {?false, ?T("操作速度太快"), Type}};
        _ ->
            case partner_comment:to_like_comment(Role, PartnerBid, CommentId, Type) of
                {false, Msg} ->
                    {reply, {?false, Msg, Type}};
                {ok, NRole} ->
                    {reply, {?true, ?T("成功对该评论进行操作"), Type}, NRole}
            end
    end;

%% 请求符文重铸次数
handle(11048, {}, Role) ->
    partner_artifact:push_artifact_ref_count(Role),
    ok;

%% 融合升星红点处理
handle(11055, {IsPoint}, Role) when IsPoint == ?true orelse IsPoint == ?false ->
    NRole = var:set_var(Role, day, ?var_day_partner_star_point, IsPoint),
    {ok, NRole};

%% 请求融合升星红点
handle(11056, _, Role) ->
    {reply, {var:get_var(Role, day, ?var_day_partner_star_point, ?true)}};

%% 英雄分享
handle(11060, {Id, Channel}, Role) ->
    case partner_share:share(Role, Id, Channel) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        _ ->
            {reply, {?true, ?T("")}}
    end;

%% 查看对方英雄信息
handle(11061, {RId, SrvId, Id}, Role) ->
    role_view:find(Role, {RId, SrvId}, {partner, Id}),
    ok;

%% 查看分享的英雄信息
handle(11062, {Id, SrvId}, _Role) ->
    partner_share:look_share(SrvId, Id),
    ok;

%% 查看英雄属性
handle(11063, {Id}, Role) ->
    role_view:find_attr(Role, Id),
    ok;

%% 英雄回退
handle(11065, {Id}, Role) ->
    role:send_buff_begin(),
    case partner_decompose:partner_rollback(Role, Id) of
        {ok, Award, NRole} ->
            role:send_buff_flush(),
            {reply, {?true, <<>>, Award, Id}, NRole};
        {false, Msg} ->
            role:send_buff_clean(),
            {reply, {?false, Msg, [], Id}}
    end;

%% 英雄回退信息
handle(11066, {Id}, Role) ->
    case partner_decompose:partner_rollback_info(Role, Id) of
        {false, Msg} ->
            {reply, {?false, Msg, []}};
        {ok, List} ->
            {reply, {?true, <<>>, List}}
    end;

%% 英雄重生信息
handle(11067, {Id}, Role) ->
    partner_born:push(Role, Id),
    ok;

%% 英雄重生
handle(11068, {Id}, Role) ->
    case partner_born:born(Role, Id) of 
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole};
        {false, Reason} ->
            {reply, {?false, Reason}}
    end;

%% 查看最强英雄信息
handle(11070, {Id}, Role) ->
    {L1, L2, Bid} = stronger_lib:find(Role, Id),
    {reply, {Bid, L1, L2}};

%% 英雄分解
handle(11071, {Id}, Role) ->
    role:send_buff_begin(),
    case partner_decompose:partner_return(Role, Id) of
        {ok, NRole} ->
            role:send_buff_flush(),
            {reply, {?true, <<>>}, NRole};
        {false, Msg} ->
            role:send_buff_clean(),
            {reply, {?false, Msg}}
    end;

%% 英雄分解信息
handle(11072, {Ids}, Role) ->
    case partner_decompose:partner_decompose_info(Role, [Ids], [], [], partner_rebirth) of
        {false, Msg} ->
            {reply, {?false, Msg, []}};
        {ok, List, AddItems} ->
            Items = [{BId, 1}|| #item{base_id = BId} <- AddItems],
            {reply, {?true, <<>>, List ++ Items}}
    end;

%% 英雄皮肤重生
handle(11074, {Ids}, Role) ->
    role:send_buff_begin(),
    case partner_decompose:partner_skin_return(Role, Ids) of
        {ok, NRole} ->
            role:send_buff_flush(),
            {reply, {?true, <<>>}, NRole};
        {false, Msg} ->
            role:send_buff_clean(),
            {reply, {?false, Msg}}
    end;

%% 英雄分解信息
handle(11075, {Ids}, Role) ->
    case partner_decompose:partner_decompose_info(Role, Ids, [], [], partner_decompose) of
        {false, Msg} ->
            {reply, {?false, Msg, []}};
        {ok, List, AddItems} ->
            Items = [{BId, 1}|| #item{base_id = BId} <- AddItems],
            {reply, {?true, <<>>, List ++ Items}}
    end;

%% 英雄分解
handle(11076, {Ids}, Role) ->
    case partner_decompose:partner_decompose(Role, Ids) of
        {ok, NRole} ->
            {reply, {?true, <<>>, Ids}, NRole};
        {false, Msg} ->
            {reply, {?false, Msg, Ids}}
    end;

handle(11079, {BaseId, Num}, Role) ->
    {reply, partner_eqm:auto_compound_preview(Role, BaseId, Num)};

%% 装备合成
handle(11080, {BaseId, Num}, Role) ->
    case partner_eqm:compound(Role, BaseId, Num) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole}
    end;

%% 装备一键合成
handle(11081, {BaseId, Num}, Role) ->
    case partner_eqm:auto_compound(Role, BaseId, Num) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole}
    end;

%% 装备合成日志
handle(11082, {}, Role) ->
    partner_eqm:push_compound_logs(Role),
    ok;

%% 英雄分解信息
handle(11086, {Id}, Role) ->
    case partner_holy_eqm:show_holy_eqm_attr(Role, Id) of
        {AllAttr, Power} ->
            {reply, {Id, Power, AllAttr}};
        _ ->
            skip
    end;

%% 英雄分解信息
handle(11087, {Ids}, Role) ->
    case partner_decompose:partner_decompose_info(Role, Ids, [], []) of
        {false, Msg} ->
            {reply, {?false, Msg, []}};
        {ok, List, AddItems} ->
            Items = [{BId, 1}|| #item{base_id = BId} <- AddItems],
            {reply, {?true, <<>>, List ++ Items}}
    end;

%% 神装出售材料返回
handle(11088, {ItemIds}, Role) ->
    case partner_holy_eqm:holy_eqm_sell_info(Role, ItemIds) of
        {false, Reason} ->
            {reply, {?false, Reason, []}};
        {ok, List} ->
            {reply, {?true, <<>>, List}}
    end;

%% 神装出售
handle(11089, {ItemIds}, Role) ->
    case partner_holy_eqm:holy_eqm_sell(Role, ItemIds) of
        {false, Reason} ->
            {reply, {?false, Reason}};
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole}
    end;

%% 保存神装重置
handle(11090, {PartnerId, ItemId, _Type}, Role) ->
    case partner_holy_eqm:holy_eqm_ref_save(Role, PartnerId, ItemId) of
        {false, Reason} ->
            {reply, {?false, Reason}};
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole}
    end;

%% 请求神装信息
handle(11092, {PartnerIds}, Role) ->
    L = partner_holy_eqm:info(Role, PartnerIds),
    {reply, {L}};

%% 穿戴神装
handle(11093, {PartnerId, ItemId, ?true}, Role) ->
    case partner_holy_eqm:dress_holy_eqm(Role, PartnerId, ItemId) of
        {false, Reason} ->
            {reply, {?false, Reason}};
        {ok, NRole} ->
            role:redirect(NRole, 25220, {}),
            {reply, {?true, <<>>}, NRole}
    end;

%% 卸下神装
handle(11093, {PartnerId, ItemId, _}, Role) ->
    case partner_holy_eqm:drop_holy_eqm(Role, PartnerId, ItemId) of
        {false, Reason} ->
            {reply, {?false, Reason}};
        {ok, NRole} ->
            role:redirect(NRole, 25220, {}),
            {reply, {?true, <<>>}, NRole}
    end;

%% 重置神装
handle(11094, {PartnerId, ItemId, LockPosL}, Role) ->
    role:send_buff_begin(),
    case partner_holy_eqm:holy_eqm_ref(Role, PartnerId, ItemId, LockPosL) of
        {false, Reason} ->
            role:send_buff_clean(),
            {reply, {?false, Reason}};
        {ok, NRole} ->
            role:send_buff_flush(),
            {reply, {?true, ?T("洗练成功")}, NRole}
    end;

%% 天赋技能学习
handle(11096, {PartnerId, Pos, SkillId}, Role) ->
    case partner_skill:learn(Role, PartnerId, Pos, SkillId) of
        {false, Msg} ->
            {reply, {PartnerId, ?false, Msg, []}};
        {ok, NRole, PushList} ->
            {reply, {PartnerId, ?true, <<>>, PushList}, NRole}
    end;

%% 天赋技能升级
handle(11097, {PartnerId, Pos}, Role) ->
    case partner_skill:lev_up(Role, PartnerId, Pos) of
        {false, Msg} ->
            {reply, {PartnerId, ?false, Msg, []}};
        {ok, NRole, PushList} ->
            notice:alert(?T("技能升级成功")),
            {reply, {PartnerId, ?true, <<>>, PushList}, NRole}
    end;

%% 天赋技能遗忘
handle(11098, {PartnerId, Pos}, Role) ->
    case partner_skill:forget(Role, PartnerId, Pos) of
        {false, Msg} ->
            {reply, {PartnerId, ?false, Msg, []}};
        {ok, NRole, PushList} ->
            {reply, {PartnerId, ?true, <<>>, PushList}, NRole}
    end;

%% 请求天赋技能信息
handle(11099, {PartnerIds}, Role) ->
    L = partner_skill:info(Role, PartnerIds),
    {reply, {L}};

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
