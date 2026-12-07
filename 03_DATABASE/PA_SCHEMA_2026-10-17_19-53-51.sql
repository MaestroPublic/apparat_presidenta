--
-- PostgreSQL database dump
--

\restrict HG4oZyhA7ktblzGUutSF54dzVpXO8s0D4L3Wg8LonLbAIJZTwdIjKp4wfR3hzLG

-- Dumped from database version 18.6
-- Dumped by pg_dump version 18.6

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET transaction_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Name: set_updated_at(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.set_updated_at() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$;


SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: candidacy_slate; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.candidacy_slate (
    id bigint NOT NULL,
    run_id uuid NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    ticker character varying(10),
    entity_name character varying(255),
    ticker_resolution_status character varying(20) DEFAULT 'UNRESOLVED'::character varying NOT NULL,
    candidate_status character varying(40) DEFAULT 'PRELIMINARY'::character varying NOT NULL,
    candidate_origin character varying(30) DEFAULT 'METACONSENSUS'::character varying NOT NULL,
    thesis text NOT NULL,
    thesis_last_updated_at timestamp with time zone DEFAULT now() NOT NULL,
    metas_aligned character varying(20)[] DEFAULT '{}'::character varying[] NOT NULL,
    categories_aligned character varying(50)[] DEFAULT '{}'::character varying[] NOT NULL,
    source_dec_ids bigint[] DEFAULT '{}'::bigint[] NOT NULL,
    enrichment_type character varying(100)[] DEFAULT '{}'::character varying[] NOT NULL,
    key_catalysts text[] DEFAULT '{}'::text[] NOT NULL,
    risk_flags text[] DEFAULT '{}'::text[] NOT NULL,
    contradiction_summary text,
    conviction_level character varying(20) DEFAULT 'PRELIMINARY'::character varying NOT NULL,
    conviction_reason text,
    fed_meta_risk_score smallint,
    public_meta_risk_score smallint,
    timely_meta_risk_score smallint,
    insider_meta_risk_score smallint,
    meta_risk_score_average numeric(5,2),
    stock_riser_score smallint,
    score_status character varying(30) DEFAULT 'NOT_STARTED'::character varying NOT NULL,
    score_evidence_summary text,
    scores_frozen_at timestamp with time zone,
    technical_analysis_status character varying(30) DEFAULT 'NOT_STARTED'::character varying NOT NULL,
    technical_analysis_completed_at timestamp with time zone,
    technical_direction character varying(20),
    technical_analysis_output jsonb DEFAULT '{}'::jsonb NOT NULL,
    ai_tech_agreement character varying(20),
    final_selection_status character varying(30) DEFAULT 'NOT_DECIDED'::character varying NOT NULL,
    signal_direction character varying(10),
    entry_low numeric(14,4),
    entry_high numeric(14,4),
    target_price numeric(14,4),
    stop_loss numeric(14,4),
    hold_horizon character varying(20),
    setup_summary text,
    final_signal_reason text,
    rocketchat_posted_at timestamp with time zone,
    feedback_score smallint,
    feedback_notes text,
    outcome_actual text,
    outcome_observed_at timestamp with time zone,
    analysis_version character varying(100),
    notes text,
    CONSTRAINT candidacy_slate_ai_tech_agreement_check CHECK (((ai_tech_agreement IS NULL) OR ((ai_tech_agreement)::text = ANY ((ARRAY['ALIGNED'::character varying, 'CONFLICTING'::character varying, 'MIXED'::character varying, 'INSUFFICIENT'::character varying])::text[])))),
    CONSTRAINT candidacy_slate_candidate_origin_check CHECK (((candidate_origin)::text = ANY ((ARRAY['METACONSENSUS'::character varying, 'ADMIN_BOLO'::character varying, 'ADMIN_WATCHLIST'::character varying, 'ADMIN_SCREENER'::character varying, 'ADMIN_HOLDINGS'::character varying, 'FOLLOW_UP'::character varying])::text[]))),
    CONSTRAINT candidacy_slate_candidate_status_check CHECK (((candidate_status)::text = ANY ((ARRAY['PRELIMINARY'::character varying, 'DEC_RESEARCH_ACTIVE'::character varying, 'DEC_RESEARCH_COMPLETE'::character varying, 'READY_FOR_SCORING'::character varying, 'SCORES_FROZEN'::character varying, 'TECHNICAL_ANALYSIS_COMPLETE'::character varying, 'FINALIZED'::character varying, 'WATCHLIST'::character varying, 'PASSED'::character varying, 'REJECTED'::character varying, 'INSUFFICIENT_DATA'::character varying])::text[]))),
    CONSTRAINT candidacy_slate_candidate_target_check CHECK (((ticker IS NOT NULL) OR (entity_name IS NOT NULL))),
    CONSTRAINT candidacy_slate_conviction_level_check CHECK (((conviction_level)::text = ANY ((ARRAY['PRELIMINARY'::character varying, 'HIGH'::character varying, 'MEDIUM'::character varying, 'LOW'::character varying, 'INSUFFICIENT_DATA'::character varying])::text[]))),
    CONSTRAINT candidacy_slate_entry_high_check CHECK (((entry_high IS NULL) OR (entry_high >= (0)::numeric))),
    CONSTRAINT candidacy_slate_entry_low_check CHECK (((entry_low IS NULL) OR (entry_low >= (0)::numeric))),
    CONSTRAINT candidacy_slate_entry_range_check CHECK (((entry_low IS NULL) OR (entry_high IS NULL) OR (entry_low <= entry_high))),
    CONSTRAINT candidacy_slate_fed_meta_risk_score_check CHECK (((fed_meta_risk_score IS NULL) OR ((fed_meta_risk_score >= 0) AND (fed_meta_risk_score <= 100)))),
    CONSTRAINT candidacy_slate_feedback_score_check CHECK (((feedback_score IS NULL) OR ((feedback_score >= 0) AND (feedback_score <= 100)))),
    CONSTRAINT candidacy_slate_final_selection_status_check CHECK (((final_selection_status)::text = ANY ((ARRAY['NOT_DECIDED'::character varying, 'SIGNAL_SELECTED'::character varying, 'WATCHLIST'::character varying, 'PASSED'::character varying, 'REJECTED'::character varying, 'INSUFFICIENT_DATA'::character varying])::text[]))),
    CONSTRAINT candidacy_slate_hold_horizon_check CHECK (((hold_horizon IS NULL) OR ((hold_horizon)::text = ANY ((ARRAY['SWING'::character varying, 'POSITION'::character varying, 'LONG_TERM'::character varying])::text[])))),
    CONSTRAINT candidacy_slate_insider_meta_risk_score_check CHECK (((insider_meta_risk_score IS NULL) OR ((insider_meta_risk_score >= 0) AND (insider_meta_risk_score <= 100)))),
    CONSTRAINT candidacy_slate_meta_risk_score_average_check CHECK (((meta_risk_score_average IS NULL) OR ((meta_risk_score_average >= (0)::numeric) AND (meta_risk_score_average <= (100)::numeric)))),
    CONSTRAINT candidacy_slate_metas_aligned_check CHECK ((metas_aligned <@ ARRAY['FedMeta'::character varying, 'PublicMeta'::character varying, 'TimelyMeta'::character varying, 'InsiderMeta'::character varying])),
    CONSTRAINT candidacy_slate_public_meta_risk_score_check CHECK (((public_meta_risk_score IS NULL) OR ((public_meta_risk_score >= 0) AND (public_meta_risk_score <= 100)))),
    CONSTRAINT candidacy_slate_resolved_ticker_check CHECK ((((ticker_resolution_status)::text <> 'RESOLVED'::text) OR (ticker IS NOT NULL))),
    CONSTRAINT candidacy_slate_score_status_check CHECK (((score_status)::text = ANY ((ARRAY['NOT_STARTED'::character varying, 'IN_PROGRESS'::character varying, 'INSUFFICIENT_DATA'::character varying, 'COMPLETE'::character varying, 'FROZEN'::character varying])::text[]))),
    CONSTRAINT candidacy_slate_scores_frozen_check CHECK (((((score_status)::text <> 'FROZEN'::text) AND (scores_frozen_at IS NULL)) OR (((score_status)::text = 'FROZEN'::text) AND (scores_frozen_at IS NOT NULL) AND (fed_meta_risk_score IS NOT NULL) AND (public_meta_risk_score IS NOT NULL) AND (timely_meta_risk_score IS NOT NULL) AND (insider_meta_risk_score IS NOT NULL) AND (stock_riser_score IS NOT NULL)))),
    CONSTRAINT candidacy_slate_selected_signal_check CHECK ((((final_selection_status)::text <> 'SIGNAL_SELECTED'::text) OR ((ticker IS NOT NULL) AND (signal_direction IS NOT NULL) AND (setup_summary IS NOT NULL) AND (final_signal_reason IS NOT NULL)))),
    CONSTRAINT candidacy_slate_signal_direction_check CHECK (((signal_direction IS NULL) OR ((signal_direction)::text = ANY ((ARRAY['LONG'::character varying, 'SHORT'::character varying])::text[])))),
    CONSTRAINT candidacy_slate_stock_riser_score_check CHECK (((stock_riser_score IS NULL) OR ((stock_riser_score >= 0) AND (stock_riser_score <= 100)))),
    CONSTRAINT candidacy_slate_stop_loss_check CHECK (((stop_loss IS NULL) OR (stop_loss >= (0)::numeric))),
    CONSTRAINT candidacy_slate_target_price_check CHECK (((target_price IS NULL) OR (target_price >= (0)::numeric))),
    CONSTRAINT candidacy_slate_technical_analysis_completed_at_check CHECK (((technical_analysis_completed_at IS NULL) OR ((technical_analysis_status)::text = ANY ((ARRAY['COMPLETED'::character varying, 'INSUFFICIENT_DATA'::character varying, 'FAILED'::character varying])::text[])))),
    CONSTRAINT candidacy_slate_technical_analysis_status_check CHECK (((technical_analysis_status)::text = ANY ((ARRAY['NOT_STARTED'::character varying, 'QUEUED'::character varying, 'IN_PROGRESS'::character varying, 'COMPLETED'::character varying, 'INSUFFICIENT_DATA'::character varying, 'FAILED'::character varying])::text[]))),
    CONSTRAINT candidacy_slate_technical_direction_check CHECK (((technical_direction IS NULL) OR ((technical_direction)::text = ANY ((ARRAY['BULLISH'::character varying, 'BEARISH'::character varying, 'NEUTRAL'::character varying, 'INSUFFICIENT_DATA'::character varying])::text[])))),
    CONSTRAINT candidacy_slate_ticker_resolution_status_check CHECK (((ticker_resolution_status)::text = ANY ((ARRAY['RESOLVED'::character varying, 'UNRESOLVED'::character varying, 'UNCERTAIN'::character varying, 'NOT_APPLICABLE'::character varying])::text[]))),
    CONSTRAINT candidacy_slate_timely_meta_risk_score_check CHECK (((timely_meta_risk_score IS NULL) OR ((timely_meta_risk_score >= 0) AND (timely_meta_risk_score <= 100))))
);


--
-- Name: candidacy_slate_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.candidacy_slate_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: candidacy_slate_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.candidacy_slate_id_seq OWNED BY public.candidacy_slate.id;


--
-- Name: directed_event_catalysts; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.directed_event_catalysts (
    dec_id bigint NOT NULL,
    run_id uuid NOT NULL,
    candidate_id bigint,
    parent_dec_id bigint,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    assigned_at timestamp with time zone,
    started_at timestamp with time zone,
    completed_at timestamp with time zone,
    reviewed_at timestamp with time zone,
    created_by character varying(30) DEFAULT 'META_CONSENSUS'::character varying NOT NULL,
    target_ticker character varying(10),
    target_entity character varying(255),
    ticker_resolution_status character varying(20) DEFAULT 'UNRESOLVED'::character varying NOT NULL,
    candidate_thesis text,
    research_question text NOT NULL,
    confirmation_criteria text,
    contradiction_criteria text,
    assigned_ai character varying(30) NOT NULL,
    research_type character varying(40) NOT NULL,
    priority character varying(20) DEFAULT 'MEDIUM'::character varying NOT NULL,
    status character varying(30) DEFAULT 'PENDING'::character varying NOT NULL,
    task_origin character varying(30) DEFAULT 'METACONSENSUS'::character varying NOT NULL,
    scraper_request jsonb DEFAULT '{}'::jsonb NOT NULL,
    result_summary text,
    result_direction character varying(20),
    result_confidence character varying(20),
    result_evidence_references jsonb DEFAULT '{}'::jsonb NOT NULL,
    result_evidence_links text[] DEFAULT '{}'::text[] NOT NULL,
    result_source_table_references jsonb DEFAULT '{}'::jsonb CONSTRAINT directed_event_catalysts_result_source_table_reference_not_null NOT NULL,
    result_analysis text,
    result_unknowns_or_caveats text,
    result_risk_flags text[] DEFAULT '{}'::text[] NOT NULL,
    result_written_at timestamp with time zone,
    review_decision character varying(30),
    review_notes text,
    follow_up_required boolean DEFAULT false NOT NULL,
    follow_up_question text,
    analysis_version character varying(100),
    notes text,
    CONSTRAINT directed_event_catalysts_assigned_ai_check CHECK (((assigned_ai)::text = ANY ((ARRAY['FED_META'::character varying, 'PUBLIC_META'::character varying, 'TIMELY_META'::character varying, 'INSIDER_META'::character varying])::text[]))),
    CONSTRAINT directed_event_catalysts_completed_at_check CHECK (((completed_at IS NULL) OR ((status)::text = ANY ((ARRAY['COMPLETED'::character varying, 'VALIDATED'::character varying, 'INSUFFICIENT_EVIDENCE'::character varying, 'FOLLOW_UP_REQUIRED'::character varying, 'REJECTED'::character varying, 'FAILED'::character varying])::text[])))),
    CONSTRAINT directed_event_catalysts_created_by_check CHECK (((created_by)::text = ANY ((ARRAY['META_CONSENSUS'::character varying, 'ADMIN'::character varying, 'SYSTEM'::character varying])::text[]))),
    CONSTRAINT directed_event_catalysts_dec_status_review_consistency_check CHECK (((review_decision IS NULL) OR (((review_decision)::text = 'ACCEPTED'::text) AND ((status)::text = 'VALIDATED'::text)) OR (((review_decision)::text = 'NEEDS_MORE_RESEARCH'::text) AND ((status)::text = 'FOLLOW_UP_REQUIRED'::text)) OR (((review_decision)::text = 'REJECTED'::text) AND ((status)::text = 'REJECTED'::text)) OR (((review_decision)::text = 'INSUFFICIENT_EVIDENCE'::text) AND ((status)::text = 'INSUFFICIENT_EVIDENCE'::text)))),
    CONSTRAINT directed_event_catalysts_follow_up_check CHECK ((((follow_up_required = false) AND (follow_up_question IS NULL)) OR ((follow_up_required = true) AND (follow_up_question IS NOT NULL)))),
    CONSTRAINT directed_event_catalysts_follow_up_status_check CHECK (((follow_up_required = false) OR ((status)::text = 'FOLLOW_UP_REQUIRED'::text))),
    CONSTRAINT directed_event_catalysts_priority_check CHECK (((priority)::text = ANY ((ARRAY['HIGH'::character varying, 'MEDIUM'::character varying, 'LOW'::character varying])::text[]))),
    CONSTRAINT directed_event_catalysts_research_type_check CHECK (((research_type)::text = ANY ((ARRAY['SCRAPE_REQUEST'::character varying, 'REANALYSIS_REQUEST'::character varying, 'ENTITY_RESOLUTION'::character varying, 'CROSS_META_VERIFICATION'::character varying, 'CONTRADICTION_CHECK'::character varying, 'CATALYST_TIMING_CHECK'::character varying])::text[]))),
    CONSTRAINT directed_event_catalysts_result_confidence_check CHECK (((result_confidence IS NULL) OR ((result_confidence)::text = ANY ((ARRAY['HIGH'::character varying, 'MEDIUM'::character varying, 'LOW'::character varying, 'INSUFFICIENT'::character varying])::text[])))),
    CONSTRAINT directed_event_catalysts_result_direction_check CHECK (((result_direction IS NULL) OR ((result_direction)::text = ANY ((ARRAY['CONFIRMING'::character varying, 'CONTRADICTING'::character varying, 'MIXED'::character varying, 'NEUTRAL'::character varying, 'INSUFFICIENT_DATA'::character varying, 'UNCERTAIN'::character varying])::text[])))),
    CONSTRAINT directed_event_catalysts_review_decision_check CHECK (((review_decision IS NULL) OR ((review_decision)::text = ANY ((ARRAY['ACCEPTED'::character varying, 'NEEDS_MORE_RESEARCH'::character varying, 'REJECTED'::character varying, 'INSUFFICIENT_EVIDENCE'::character varying])::text[])))),
    CONSTRAINT directed_event_catalysts_reviewed_at_check CHECK (((reviewed_at IS NULL) OR (review_decision IS NOT NULL))),
    CONSTRAINT directed_event_catalysts_status_check CHECK (((status)::text = ANY ((ARRAY['PENDING'::character varying, 'ASSIGNED'::character varying, 'IN_PROGRESS'::character varying, 'COMPLETED'::character varying, 'VALIDATED'::character varying, 'INSUFFICIENT_EVIDENCE'::character varying, 'FOLLOW_UP_REQUIRED'::character varying, 'REJECTED'::character varying, 'FAILED'::character varying, 'CANCELLED'::character varying])::text[]))),
    CONSTRAINT directed_event_catalysts_target_check CHECK (((target_ticker IS NOT NULL) OR (target_entity IS NOT NULL))),
    CONSTRAINT directed_event_catalysts_task_origin_check CHECK (((task_origin)::text = ANY ((ARRAY['METACONSENSUS'::character varying, 'ADMIN_INPUT'::character varying, 'FOLLOW_UP'::character varying])::text[]))),
    CONSTRAINT directed_event_catalysts_ticker_resolution_status_check CHECK (((ticker_resolution_status)::text = ANY ((ARRAY['RESOLVED'::character varying, 'UNRESOLVED'::character varying, 'UNCERTAIN'::character varying, 'NOT_APPLICABLE'::character varying])::text[])))
);


--
-- Name: directed_event_catalysts_dec_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.directed_event_catalysts_dec_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: directed_event_catalysts_dec_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.directed_event_catalysts_dec_id_seq OWNED BY public.directed_event_catalysts.dec_id;


--
-- Name: fed_meta_cot_db; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.fed_meta_cot_db (
    id bigint NOT NULL,
    run_id uuid NOT NULL,
    fed_meta_id bigint,
    dec_id bigint,
    scraped_at timestamp with time zone DEFAULT now() NOT NULL,
    processed_at timestamp with time zone,
    record_status character varying(30) DEFAULT 'NEW'::character varying NOT NULL,
    scrape_origin character varying(20) DEFAULT 'HOURLY'::character varying NOT NULL,
    source_external_id character varying(255),
    source_url text,
    source_published_at timestamp with time zone,
    report_date date NOT NULL,
    report_type character varying(50),
    market_code character varying(100),
    market_name character varying(255) NOT NULL,
    exchange_name character varying(255),
    asset_class character varying(100),
    sector_name character varying(100),
    ticker character varying(10),
    ticker_resolution_status character varying(20) DEFAULT 'NOT_APPLICABLE'::character varying NOT NULL,
    open_interest bigint,
    asset_mgr_long bigint,
    asset_mgr_short bigint,
    leveraged_long bigint,
    leveraged_short bigint,
    dealer_long bigint,
    dealer_short bigint,
    non_commercial_long bigint,
    non_commercial_short bigint,
    commercial_long bigint,
    commercial_short bigint,
    nonreportable_long bigint,
    nonreportable_short bigint,
    asset_mgr_spread bigint,
    leveraged_spread bigint,
    non_commercial_spread bigint,
    change_in_open_interest bigint,
    change_in_asset_mgr_long bigint,
    change_in_asset_mgr_short bigint,
    change_in_leveraged_long bigint,
    change_in_leveraged_short bigint,
    change_in_non_commercial_long bigint,
    change_in_non_commercial_short bigint,
    net_asset_mgr_position bigint,
    net_leveraged_position bigint,
    net_non_commercial_position bigint,
    net_commercial_position bigint,
    positioning_direction character varying(20),
    positioning_extreme_level character varying(20),
    reversal_risk_level character varying(20),
    macro_direction character varying(20),
    sector_theme text[] DEFAULT '{}'::text[] NOT NULL,
    related_tickers text[] DEFAULT '{}'::text[] NOT NULL,
    event_summary text,
    verified_facts text,
    interpretation text,
    unknowns_or_caveats text,
    risk_flags text[] DEFAULT '{}'::text[] NOT NULL,
    caution_tags text[] DEFAULT '{}'::text[] NOT NULL,
    evidence_links text[] DEFAULT '{}'::text[] NOT NULL,
    evidence_strength character varying(20),
    urgency character varying(20),
    confidence_level character varying(20),
    analysis_version character varying(100),
    analysis_notes text,
    raw_payload jsonb DEFAULT '{}'::jsonb NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT fed_meta_cot_db_asset_mgr_long_check CHECK (((asset_mgr_long IS NULL) OR (asset_mgr_long >= 0))),
    CONSTRAINT fed_meta_cot_db_asset_mgr_short_check CHECK (((asset_mgr_short IS NULL) OR (asset_mgr_short >= 0))),
    CONSTRAINT fed_meta_cot_db_commercial_long_check CHECK (((commercial_long IS NULL) OR (commercial_long >= 0))),
    CONSTRAINT fed_meta_cot_db_commercial_short_check CHECK (((commercial_short IS NULL) OR (commercial_short >= 0))),
    CONSTRAINT fed_meta_cot_db_confidence_level_check CHECK (((confidence_level IS NULL) OR ((confidence_level)::text = ANY ((ARRAY['HIGH'::character varying, 'MEDIUM'::character varying, 'LOW'::character varying, 'INSUFFICIENT'::character varying])::text[])))),
    CONSTRAINT fed_meta_cot_db_dealer_long_check CHECK (((dealer_long IS NULL) OR (dealer_long >= 0))),
    CONSTRAINT fed_meta_cot_db_dealer_short_check CHECK (((dealer_short IS NULL) OR (dealer_short >= 0))),
    CONSTRAINT fed_meta_cot_db_dec_origin_check CHECK (((((scrape_origin)::text = 'HOURLY'::text) AND (dec_id IS NULL)) OR (((scrape_origin)::text = 'DEC_SCRAPE'::text) AND (dec_id IS NOT NULL)))),
    CONSTRAINT fed_meta_cot_db_evidence_strength_check CHECK (((evidence_strength IS NULL) OR ((evidence_strength)::text = ANY ((ARRAY['HIGH'::character varying, 'MEDIUM'::character varying, 'LOW'::character varying, 'INSUFFICIENT'::character varying])::text[])))),
    CONSTRAINT fed_meta_cot_db_leveraged_long_check CHECK (((leveraged_long IS NULL) OR (leveraged_long >= 0))),
    CONSTRAINT fed_meta_cot_db_leveraged_short_check CHECK (((leveraged_short IS NULL) OR (leveraged_short >= 0))),
    CONSTRAINT fed_meta_cot_db_macro_direction_check CHECK (((macro_direction IS NULL) OR ((macro_direction)::text = ANY ((ARRAY['RISK_ON'::character varying, 'RISK_OFF'::character varying, 'TRANSITIONAL'::character varying, 'MIXED'::character varying, 'UNCERTAIN'::character varying])::text[])))),
    CONSTRAINT fed_meta_cot_db_non_commercial_long_check CHECK (((non_commercial_long IS NULL) OR (non_commercial_long >= 0))),
    CONSTRAINT fed_meta_cot_db_non_commercial_short_check CHECK (((non_commercial_short IS NULL) OR (non_commercial_short >= 0))),
    CONSTRAINT fed_meta_cot_db_nonreportable_long_check CHECK (((nonreportable_long IS NULL) OR (nonreportable_long >= 0))),
    CONSTRAINT fed_meta_cot_db_nonreportable_short_check CHECK (((nonreportable_short IS NULL) OR (nonreportable_short >= 0))),
    CONSTRAINT fed_meta_cot_db_open_interest_check CHECK (((open_interest IS NULL) OR (open_interest >= 0))),
    CONSTRAINT fed_meta_cot_db_positioning_direction_check CHECK (((positioning_direction IS NULL) OR ((positioning_direction)::text = ANY ((ARRAY['NET_LONG'::character varying, 'NET_SHORT'::character varying, 'INCREASING_LONG'::character varying, 'INCREASING_SHORT'::character varying, 'DECREASING_LONG'::character varying, 'DECREASING_SHORT'::character varying, 'NEUTRAL'::character varying, 'MIXED'::character varying, 'UNCERTAIN'::character varying])::text[])))),
    CONSTRAINT fed_meta_cot_db_positioning_extreme_level_check CHECK (((positioning_extreme_level IS NULL) OR ((positioning_extreme_level)::text = ANY ((ARRAY['EXTREME_LONG'::character varying, 'HIGH_LONG'::character varying, 'MODERATE_LONG'::character varying, 'NEUTRAL'::character varying, 'MODERATE_SHORT'::character varying, 'HIGH_SHORT'::character varying, 'EXTREME_SHORT'::character varying, 'UNKNOWN'::character varying, 'INSUFFICIENT_DATA'::character varying])::text[])))),
    CONSTRAINT fed_meta_cot_db_record_status_check CHECK (((record_status)::text = ANY ((ARRAY['NEW'::character varying, 'PROCESSING'::character varying, 'PROCESSED'::character varying, 'REPROCESS_NEEDED'::character varying, 'FAILED'::character varying, 'IGNORED'::character varying, 'STALE'::character varying])::text[]))),
    CONSTRAINT fed_meta_cot_db_reversal_risk_level_check CHECK (((reversal_risk_level IS NULL) OR ((reversal_risk_level)::text = ANY ((ARRAY['HIGH'::character varying, 'MEDIUM'::character varying, 'LOW'::character varying, 'UNKNOWN'::character varying, 'INSUFFICIENT_DATA'::character varying])::text[])))),
    CONSTRAINT fed_meta_cot_db_scrape_origin_check CHECK (((scrape_origin)::text = ANY ((ARRAY['HOURLY'::character varying, 'DEC_SCRAPE'::character varying])::text[]))),
    CONSTRAINT fed_meta_cot_db_ticker_resolution_status_check CHECK (((ticker_resolution_status)::text = ANY ((ARRAY['RESOLVED'::character varying, 'UNRESOLVED'::character varying, 'UNCERTAIN'::character varying, 'NOT_APPLICABLE'::character varying])::text[]))),
    CONSTRAINT fed_meta_cot_db_urgency_check CHECK (((urgency IS NULL) OR ((urgency)::text = ANY ((ARRAY['IMMEDIATE'::character varying, 'HIGH'::character varying, 'MEDIUM'::character varying, 'LOW'::character varying, 'NONE'::character varying, 'UNKNOWN'::character varying])::text[]))))
);


--
-- Name: fed_meta_cot_db_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.fed_meta_cot_db_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: fed_meta_cot_db_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.fed_meta_cot_db_id_seq OWNED BY public.fed_meta_cot_db.id;


--
-- Name: fed_meta_db; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.fed_meta_db (
    id bigint NOT NULL,
    run_id uuid NOT NULL,
    dec_id bigint,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    processed_at timestamp with time zone,
    record_status character varying(30) DEFAULT 'NEW'::character varying NOT NULL,
    scrape_origin character varying(20) DEFAULT 'HOURLY'::character varying NOT NULL,
    source_type character varying(30) NOT NULL,
    source_name character varying(255),
    source_url text,
    source_external_id character varying(255),
    source_published_at timestamp with time zone,
    event_date timestamp with time zone,
    entity_name character varying(255) NOT NULL,
    entity_type character varying(30),
    ticker character varying(10),
    ticker_resolution_status character varying(20) DEFAULT 'UNRESOLVED'::character varying NOT NULL,
    cik character varying(10),
    related_entities text[] DEFAULT '{}'::text[] NOT NULL,
    related_tickers text[] DEFAULT '{}'::text[] NOT NULL,
    sector_theme text[] DEFAULT '{}'::text[] NOT NULL,
    source_record_references jsonb DEFAULT '{}'::jsonb NOT NULL,
    evidence_links text[] DEFAULT '{}'::text[] NOT NULL,
    action_type character varying(50),
    action_summary text,
    event_summary text,
    verified_facts text,
    interpretation text,
    unknowns_or_caveats text,
    government_agency character varying(255),
    recipient_name character varying(255),
    award_amount numeric(18,2),
    cot_market_name character varying(255),
    money_flow_direction character varying(20),
    macro_direction character varying(20),
    fed_direction character varying(20),
    materiality_level character varying(20),
    catalyst_relevance character varying(20),
    urgency character varying(20),
    risk_flags text[] DEFAULT '{}'::text[] NOT NULL,
    caution_tags text[] DEFAULT '{}'::text[] NOT NULL,
    evidence_strength character varying(20),
    confidence_level character varying(20),
    analysis_version character varying(100),
    analysis_notes text,
    raw_payload jsonb DEFAULT '{}'::jsonb NOT NULL,
    CONSTRAINT fed_meta_db_action_type_check CHECK (((action_type IS NULL) OR ((action_type)::text = ANY ((ARRAY['SEC_FILING'::character varying, 'SEC_MATERIAL_EVENT'::character varying, 'SEC_FINANCIAL_DISCLOSURE'::character varying, 'SEC_SHARE_ISSUANCE'::character varying, 'SEC_DEBT_EVENT'::character varying, 'SEC_MERGER_ACQUISITION'::character varying, 'SEC_LEGAL_REGULATORY'::character varying, 'COT_POSITIONING'::character varying, 'COT_OPEN_INTEREST'::character varying, 'COT_MARKET_SHIFT'::character varying, 'USAS_AWARD'::character varying, 'USAS_OBLIGATION'::character varying, 'USAS_MODIFICATION'::character varying, 'USAS_CANCELLATION'::character varying, 'USAS_TERMINATION'::character varying, 'AGENCY_ACTION'::character varying, 'LEGISLATIVE_EVENT'::character varying, 'MACRO_EVENT'::character varying, 'CROSS_SOURCE_FINDING'::character varying, 'OTHER'::character varying])::text[])))),
    CONSTRAINT fed_meta_db_award_amount_check CHECK (((award_amount IS NULL) OR (award_amount >= (0)::numeric))),
    CONSTRAINT fed_meta_db_catalyst_relevance_check CHECK (((catalyst_relevance IS NULL) OR ((catalyst_relevance)::text = ANY ((ARRAY['HIGH'::character varying, 'MEDIUM'::character varying, 'LOW'::character varying, 'NONE'::character varying, 'UNKNOWN'::character varying])::text[])))),
    CONSTRAINT fed_meta_db_confidence_level_check CHECK (((confidence_level IS NULL) OR ((confidence_level)::text = ANY ((ARRAY['HIGH'::character varying, 'MEDIUM'::character varying, 'LOW'::character varying, 'INSUFFICIENT'::character varying])::text[])))),
    CONSTRAINT fed_meta_db_dec_origin_check CHECK (((((scrape_origin)::text = 'HOURLY'::text) AND (dec_id IS NULL)) OR (((scrape_origin)::text = 'DEC_SCRAPE'::text) AND (dec_id IS NOT NULL)))),
    CONSTRAINT fed_meta_db_entity_type_check CHECK (((entity_type IS NULL) OR ((entity_type)::text = ANY ((ARRAY['COMPANY'::character varying, 'GOVERNMENT_AGENCY'::character varying, 'FUND'::character varying, 'ASSET_CLASS'::character varying, 'MARKET'::character varying, 'SECTOR'::character varying, 'COUNTRY'::character varying, 'GROUP'::character varying, 'INDEX'::character varying, 'ETF'::character varying, 'COMMODITY'::character varying, 'OTHER'::character varying, 'UNKNOWN'::character varying])::text[])))),
    CONSTRAINT fed_meta_db_evidence_strength_check CHECK (((evidence_strength IS NULL) OR ((evidence_strength)::text = ANY ((ARRAY['HIGH'::character varying, 'MEDIUM'::character varying, 'LOW'::character varying, 'INSUFFICIENT'::character varying])::text[])))),
    CONSTRAINT fed_meta_db_fed_direction_check CHECK (((fed_direction IS NULL) OR ((fed_direction)::text = ANY ((ARRAY['BULLISH'::character varying, 'BEARISH'::character varying, 'NEUTRAL'::character varying, 'MIXED'::character varying, 'UNCERTAIN'::character varying])::text[])))),
    CONSTRAINT fed_meta_db_macro_direction_check CHECK (((macro_direction IS NULL) OR ((macro_direction)::text = ANY ((ARRAY['RISK_ON'::character varying, 'RISK_OFF'::character varying, 'TRANSITIONAL'::character varying, 'MIXED'::character varying, 'UNCERTAIN'::character varying])::text[])))),
    CONSTRAINT fed_meta_db_materiality_level_check CHECK (((materiality_level IS NULL) OR ((materiality_level)::text = ANY ((ARRAY['HIGH'::character varying, 'MEDIUM'::character varying, 'LOW'::character varying, 'UNKNOWN'::character varying])::text[])))),
    CONSTRAINT fed_meta_db_money_flow_direction_check CHECK (((money_flow_direction IS NULL) OR ((money_flow_direction)::text = ANY ((ARRAY['BULLISH'::character varying, 'BEARISH'::character varying, 'NEUTRAL'::character varying, 'MIXED'::character varying, 'UNCERTAIN'::character varying])::text[])))),
    CONSTRAINT fed_meta_db_record_status_check CHECK (((record_status)::text = ANY ((ARRAY['NEW'::character varying, 'PROCESSING'::character varying, 'PROCESSED'::character varying, 'REPROCESS_NEEDED'::character varying, 'FAILED'::character varying, 'IGNORED'::character varying, 'STALE'::character varying])::text[]))),
    CONSTRAINT fed_meta_db_scrape_origin_check CHECK (((scrape_origin)::text = ANY ((ARRAY['HOURLY'::character varying, 'DEC_SCRAPE'::character varying])::text[]))),
    CONSTRAINT fed_meta_db_source_type_check CHECK (((source_type)::text = ANY ((ARRAY['SEC'::character varying, 'COT'::character varying, 'USAS'::character varying, 'CROSS_SOURCE_ANALYSIS'::character varying, 'FEDERAL_AGENCY'::character varying, 'MACRO'::character varying, 'MARKET_DATA'::character varying, 'OTHER'::character varying])::text[]))),
    CONSTRAINT fed_meta_db_ticker_resolution_status_check CHECK (((ticker_resolution_status)::text = ANY ((ARRAY['RESOLVED'::character varying, 'UNRESOLVED'::character varying, 'UNCERTAIN'::character varying, 'NOT_APPLICABLE'::character varying])::text[]))),
    CONSTRAINT fed_meta_db_urgency_check CHECK (((urgency IS NULL) OR ((urgency)::text = ANY ((ARRAY['IMMEDIATE'::character varying, 'HIGH'::character varying, 'MEDIUM'::character varying, 'LOW'::character varying, 'NONE'::character varying, 'UNKNOWN'::character varying])::text[]))))
);


--
-- Name: fed_meta_db_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.fed_meta_db_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: fed_meta_db_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.fed_meta_db_id_seq OWNED BY public.fed_meta_db.id;


--
-- Name: fed_meta_sec_db; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.fed_meta_sec_db (
    id bigint NOT NULL,
    run_id uuid NOT NULL,
    fed_meta_id bigint,
    dec_id bigint,
    scraped_at timestamp with time zone DEFAULT now() NOT NULL,
    processed_at timestamp with time zone,
    record_status character varying(30) DEFAULT 'NEW'::character varying NOT NULL,
    scrape_origin character varying(20) DEFAULT 'HOURLY'::character varying NOT NULL,
    source_external_id character varying(255),
    source_url text,
    source_published_at timestamp with time zone,
    cik character varying(10) NOT NULL,
    ticker character varying(10),
    ticker_resolution_status character varying(20) DEFAULT 'UNRESOLVED'::character varying NOT NULL,
    company_name character varying(255),
    filer_name character varying(255),
    accession_number character varying(50) NOT NULL,
    form_type character varying(30) NOT NULL,
    filing_date date NOT NULL,
    filing_period_end_date date,
    filing_url text,
    local_file_path text,
    filing_title text,
    filing_summary text,
    filing_text_excerpt text,
    event_category character varying(40),
    event_subcategory character varying(100),
    is_material_event boolean,
    is_amendment boolean DEFAULT false NOT NULL,
    is_late_filing boolean DEFAULT false NOT NULL,
    flag_summary text,
    flag_details text,
    flag_tags text[] DEFAULT '{}'::text[] NOT NULL,
    verified_facts text,
    interpretation text,
    unknowns_or_caveats text,
    money_flow_direction character varying(20),
    sec_direction character varying(20),
    materiality_level character varying(20),
    catalyst_relevance character varying(20),
    revenue_concentration_change character varying(20),
    guidance_direction character varying(20),
    debt_facility_action character varying(30),
    acquisition_or_merger_signal character varying(30),
    institutional_ownership_direction character varying(30),
    risk_flags text[] DEFAULT '{}'::text[] NOT NULL,
    caution_tags text[] DEFAULT '{}'::text[] NOT NULL,
    evidence_links text[] DEFAULT '{}'::text[] NOT NULL,
    evidence_strength character varying(20),
    urgency character varying(20),
    confidence_level character varying(20),
    analysis_version character varying(100),
    analysis_notes text,
    raw_payload jsonb DEFAULT '{}'::jsonb NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT fed_meta_sec_db_acquisition_or_merger_signal_check CHECK (((acquisition_or_merger_signal IS NULL) OR ((acquisition_or_merger_signal)::text = ANY ((ARRAY['CONFIRMED_ACQUISITION'::character varying, 'CONFIRMED_MERGER'::character varying, 'CONFIRMED_DIVESTITURE'::character varying, 'POSSIBLE_SIGNAL'::character varying, 'NO_SIGNAL'::character varying, 'UNCLEAR'::character varying])::text[])))),
    CONSTRAINT fed_meta_sec_db_catalyst_relevance_check CHECK (((catalyst_relevance IS NULL) OR ((catalyst_relevance)::text = ANY ((ARRAY['HIGH'::character varying, 'MEDIUM'::character varying, 'LOW'::character varying, 'NONE'::character varying, 'UNKNOWN'::character varying])::text[])))),
    CONSTRAINT fed_meta_sec_db_cik_check CHECK (((cik)::text ~ '^[0-9]{1,10}$'::text)),
    CONSTRAINT fed_meta_sec_db_confidence_level_check CHECK (((confidence_level IS NULL) OR ((confidence_level)::text = ANY ((ARRAY['HIGH'::character varying, 'MEDIUM'::character varying, 'LOW'::character varying, 'INSUFFICIENT'::character varying])::text[])))),
    CONSTRAINT fed_meta_sec_db_debt_facility_action_check CHECK (((debt_facility_action IS NULL) OR ((debt_facility_action)::text = ANY ((ARRAY['NEW_FACILITY'::character varying, 'EXPANDED'::character varying, 'REDUCED'::character varying, 'REFINANCED'::character varying, 'REPAID'::character varying, 'DEFAULTED'::character varying, 'COVENANT_ISSUE'::character varying, 'TERMINATED'::character varying, 'NONE'::character varying, 'UNCLEAR'::character varying])::text[])))),
    CONSTRAINT fed_meta_sec_db_dec_origin_check CHECK (((((scrape_origin)::text = 'HOURLY'::text) AND (dec_id IS NULL)) OR (((scrape_origin)::text = 'DEC_SCRAPE'::text) AND (dec_id IS NOT NULL)))),
    CONSTRAINT fed_meta_sec_db_event_category_check CHECK (((event_category IS NULL) OR ((event_category)::text = ANY ((ARRAY['ACQUISITION'::character varying, 'MERGER'::character varying, 'DIVESTITURE'::character varying, 'DEBT_FACILITY_CHANGE'::character varying, 'EQUITY_OFFERING'::character varying, 'SHARE_REPURCHASE'::character varying, 'EXECUTIVE_CHANGE'::character varying, 'NEW_CONTRACT'::character varying, 'GUIDANCE_UPDATE'::character varying, 'EARNINGS_EVENT'::character varying, 'REVENUE_CONCENTRATION_CHANGE'::character varying, 'RISK_FACTOR_CHANGE'::character varying, 'GOVERNMENT_CUSTOMER_DISCLOSURE'::character varying, 'INSTITUTIONAL_OWNERSHIP_CHANGE'::character varying, 'LEGAL_OR_REGULATORY_EVENT'::character varying, 'BANKRUPTCY_RESTRUCTURING'::character varying, 'OTHER_MATERIAL_EVENT'::character varying, 'NO_MATERIAL_EVENT'::character varying, 'UNRESOLVED'::character varying])::text[])))),
    CONSTRAINT fed_meta_sec_db_evidence_strength_check CHECK (((evidence_strength IS NULL) OR ((evidence_strength)::text = ANY ((ARRAY['HIGH'::character varying, 'MEDIUM'::character varying, 'LOW'::character varying, 'INSUFFICIENT'::character varying])::text[])))),
    CONSTRAINT fed_meta_sec_db_guidance_direction_check CHECK (((guidance_direction IS NULL) OR ((guidance_direction)::text = ANY ((ARRAY['RAISED'::character varying, 'LOWERED'::character varying, 'REITERATED'::character varying, 'WITHDRAWN'::character varying, 'NOT_PROVIDED'::character varying, 'UNCLEAR'::character varying])::text[])))),
    CONSTRAINT fed_meta_sec_db_institutional_ownership_direction_check CHECK (((institutional_ownership_direction IS NULL) OR ((institutional_ownership_direction)::text = ANY ((ARRAY['INCREASING'::character varying, 'DECREASING'::character varying, 'MIXED'::character varying, 'UNCHANGED'::character varying, 'UNCLEAR'::character varying, 'NOT_APPLICABLE'::character varying])::text[])))),
    CONSTRAINT fed_meta_sec_db_materiality_level_check CHECK (((materiality_level IS NULL) OR ((materiality_level)::text = ANY ((ARRAY['HIGH'::character varying, 'MEDIUM'::character varying, 'LOW'::character varying, 'UNKNOWN'::character varying])::text[])))),
    CONSTRAINT fed_meta_sec_db_money_flow_direction_check CHECK (((money_flow_direction IS NULL) OR ((money_flow_direction)::text = ANY ((ARRAY['BULLISH'::character varying, 'BEARISH'::character varying, 'NEUTRAL'::character varying, 'MIXED'::character varying, 'UNCERTAIN'::character varying])::text[])))),
    CONSTRAINT fed_meta_sec_db_record_status_check CHECK (((record_status)::text = ANY ((ARRAY['NEW'::character varying, 'PROCESSING'::character varying, 'PROCESSED'::character varying, 'REPROCESS_NEEDED'::character varying, 'FAILED'::character varying, 'IGNORED'::character varying, 'STALE'::character varying])::text[]))),
    CONSTRAINT fed_meta_sec_db_revenue_concentration_change_check CHECK (((revenue_concentration_change IS NULL) OR ((revenue_concentration_change)::text = ANY ((ARRAY['INCREASED'::character varying, 'DECREASED'::character varying, 'UNCHANGED'::character varying, 'UNCLEAR'::character varying, 'NOT_APPLICABLE'::character varying])::text[])))),
    CONSTRAINT fed_meta_sec_db_scrape_origin_check CHECK (((scrape_origin)::text = ANY ((ARRAY['HOURLY'::character varying, 'DEC_SCRAPE'::character varying])::text[]))),
    CONSTRAINT fed_meta_sec_db_sec_direction_check CHECK (((sec_direction IS NULL) OR ((sec_direction)::text = ANY ((ARRAY['BULLISH'::character varying, 'BEARISH'::character varying, 'NEUTRAL'::character varying, 'MIXED'::character varying, 'UNCERTAIN'::character varying])::text[])))),
    CONSTRAINT fed_meta_sec_db_ticker_resolution_status_check CHECK (((ticker_resolution_status)::text = ANY ((ARRAY['RESOLVED'::character varying, 'UNRESOLVED'::character varying, 'UNCERTAIN'::character varying, 'NOT_APPLICABLE'::character varying])::text[]))),
    CONSTRAINT fed_meta_sec_db_urgency_check CHECK (((urgency IS NULL) OR ((urgency)::text = ANY ((ARRAY['IMMEDIATE'::character varying, 'HIGH'::character varying, 'MEDIUM'::character varying, 'LOW'::character varying, 'NONE'::character varying, 'UNKNOWN'::character varying])::text[]))))
);


--
-- Name: fed_meta_sec_db_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.fed_meta_sec_db_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: fed_meta_sec_db_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.fed_meta_sec_db_id_seq OWNED BY public.fed_meta_sec_db.id;


--
-- Name: fed_meta_usas_db; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.fed_meta_usas_db (
    id bigint NOT NULL,
    run_id uuid NOT NULL,
    fed_meta_id bigint,
    dec_id bigint,
    scraped_at timestamp with time zone DEFAULT now() NOT NULL,
    processed_at timestamp with time zone,
    record_status character varying(30) DEFAULT 'NEW'::character varying NOT NULL,
    scrape_origin character varying(20) DEFAULT 'HOURLY'::character varying NOT NULL,
    source_external_id character varying(255),
    source_url text,
    source_published_at timestamp with time zone,
    award_id_fain character varying(100) NOT NULL,
    action_id character varying(255),
    award_type character varying(100),
    award_description text,
    awarding_agency character varying(255),
    awarding_sub_agency character varying(255),
    funding_agency character varying(255),
    funding_sub_agency character varying(255),
    recipient_name character varying(255) NOT NULL,
    recipient_uei character varying(50),
    recipient_duns character varying(50),
    parent_recipient_name character varying(255),
    ticker character varying(10),
    ticker_resolution_status character varying(20) DEFAULT 'UNRESOLVED'::character varying NOT NULL,
    naics_code character varying(20),
    naics_description text,
    product_or_service_code character varying(20),
    product_or_service_description text,
    place_of_performance_city character varying(255),
    place_of_performance_state character varying(100),
    place_of_performance_country character varying(100),
    awarding_office_name character varying(255),
    action_date date,
    obligation_date date,
    start_date date,
    end_date date,
    last_modified_date date,
    award_amount numeric(18,2),
    federal_action_obligation numeric(18,2),
    total_obligated_amount numeric(18,2),
    potential_total_value numeric(18,2),
    action_type character varying(50),
    action_description text,
    is_new_award boolean,
    is_modification boolean,
    is_extension boolean,
    is_cancellation boolean,
    is_termination boolean,
    event_summary text,
    verified_facts text,
    interpretation text,
    unknowns_or_caveats text,
    contract_escalation_status character varying(30),
    recipient_cluster_status character varying(30),
    agency_sector_bridge_summary text,
    money_flow_direction character varying(20),
    usas_direction character varying(20),
    materiality_level character varying(20),
    catalyst_relevance character varying(20),
    sector_theme text[] DEFAULT '{}'::text[] NOT NULL,
    related_entities text[] DEFAULT '{}'::text[] NOT NULL,
    related_tickers text[] DEFAULT '{}'::text[] NOT NULL,
    risk_flags text[] DEFAULT '{}'::text[] NOT NULL,
    caution_tags text[] DEFAULT '{}'::text[] NOT NULL,
    evidence_links text[] DEFAULT '{}'::text[] NOT NULL,
    evidence_strength character varying(20),
    urgency character varying(20),
    confidence_level character varying(20),
    analysis_version character varying(100),
    analysis_notes text,
    raw_payload jsonb DEFAULT '{}'::jsonb NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT fed_meta_usas_db_action_logic_check CHECK (((NOT COALESCE(is_new_award, false)) OR ((action_type)::text = 'NEW_AWARD'::text))),
    CONSTRAINT fed_meta_usas_db_action_type_check CHECK (((action_type IS NULL) OR ((action_type)::text = ANY ((ARRAY['NEW_AWARD'::character varying, 'OBLIGATION'::character varying, 'MODIFICATION'::character varying, 'EXTENSION'::character varying, 'FUNDING_INCREASE'::character varying, 'FUNDING_DECREASE'::character varying, 'CANCELLATION'::character varying, 'TERMINATION'::character varying, 'CORRECTION'::character varying, 'OTHER'::character varying, 'UNKNOWN'::character varying])::text[])))),
    CONSTRAINT fed_meta_usas_db_award_amount_check CHECK (((award_amount IS NULL) OR (award_amount >= (0)::numeric))),
    CONSTRAINT fed_meta_usas_db_cancellation_logic_check CHECK (((NOT COALESCE(is_cancellation, false)) OR ((action_type)::text = 'CANCELLATION'::text))),
    CONSTRAINT fed_meta_usas_db_catalyst_relevance_check CHECK (((catalyst_relevance IS NULL) OR ((catalyst_relevance)::text = ANY ((ARRAY['HIGH'::character varying, 'MEDIUM'::character varying, 'LOW'::character varying, 'NONE'::character varying, 'UNKNOWN'::character varying])::text[])))),
    CONSTRAINT fed_meta_usas_db_confidence_level_check CHECK (((confidence_level IS NULL) OR ((confidence_level)::text = ANY ((ARRAY['HIGH'::character varying, 'MEDIUM'::character varying, 'LOW'::character varying, 'INSUFFICIENT'::character varying])::text[])))),
    CONSTRAINT fed_meta_usas_db_contract_escalation_status_check CHECK (((contract_escalation_status IS NULL) OR ((contract_escalation_status)::text = ANY ((ARRAY['NEW_AWARD'::character varying, 'INCREASED'::character varying, 'DECREASED'::character varying, 'MODIFIED'::character varying, 'EXTENDED'::character varying, 'CANCELLED'::character varying, 'TERMINATED'::character varying, 'NO_CHANGE'::character varying, 'UNCLEAR'::character varying])::text[])))),
    CONSTRAINT fed_meta_usas_db_dec_origin_check CHECK (((((scrape_origin)::text = 'HOURLY'::text) AND (dec_id IS NULL)) OR (((scrape_origin)::text = 'DEC_SCRAPE'::text) AND (dec_id IS NOT NULL)))),
    CONSTRAINT fed_meta_usas_db_evidence_strength_check CHECK (((evidence_strength IS NULL) OR ((evidence_strength)::text = ANY ((ARRAY['HIGH'::character varying, 'MEDIUM'::character varying, 'LOW'::character varying, 'INSUFFICIENT'::character varying])::text[])))),
    CONSTRAINT fed_meta_usas_db_federal_action_obligation_check CHECK (((federal_action_obligation IS NULL) OR (federal_action_obligation >= (0)::numeric))),
    CONSTRAINT fed_meta_usas_db_materiality_level_check CHECK (((materiality_level IS NULL) OR ((materiality_level)::text = ANY ((ARRAY['HIGH'::character varying, 'MEDIUM'::character varying, 'LOW'::character varying, 'UNKNOWN'::character varying])::text[])))),
    CONSTRAINT fed_meta_usas_db_money_flow_direction_check CHECK (((money_flow_direction IS NULL) OR ((money_flow_direction)::text = ANY ((ARRAY['BULLISH'::character varying, 'BEARISH'::character varying, 'NEUTRAL'::character varying, 'MIXED'::character varying, 'UNCERTAIN'::character varying])::text[])))),
    CONSTRAINT fed_meta_usas_db_potential_total_value_check CHECK (((potential_total_value IS NULL) OR (potential_total_value >= (0)::numeric))),
    CONSTRAINT fed_meta_usas_db_recipient_cluster_status_check CHECK (((recipient_cluster_status IS NULL) OR ((recipient_cluster_status)::text = ANY ((ARRAY['REPEATED_AWARDS'::character varying, 'MULTI_AGENCY_CLUSTER'::character varying, 'MULTI_PROGRAM_CLUSTER'::character varying, 'SINGLE_AWARD'::character varying, 'NO_CLUSTER'::character varying, 'UNCLEAR'::character varying])::text[])))),
    CONSTRAINT fed_meta_usas_db_record_status_check CHECK (((record_status)::text = ANY ((ARRAY['NEW'::character varying, 'PROCESSING'::character varying, 'PROCESSED'::character varying, 'REPROCESS_NEEDED'::character varying, 'FAILED'::character varying, 'IGNORED'::character varying, 'STALE'::character varying])::text[]))),
    CONSTRAINT fed_meta_usas_db_scrape_origin_check CHECK (((scrape_origin)::text = ANY ((ARRAY['HOURLY'::character varying, 'DEC_SCRAPE'::character varying])::text[]))),
    CONSTRAINT fed_meta_usas_db_termination_logic_check CHECK (((NOT COALESCE(is_termination, false)) OR ((action_type)::text = 'TERMINATION'::text))),
    CONSTRAINT fed_meta_usas_db_ticker_resolution_status_check CHECK (((ticker_resolution_status)::text = ANY ((ARRAY['RESOLVED'::character varying, 'UNRESOLVED'::character varying, 'UNCERTAIN'::character varying, 'NOT_APPLICABLE'::character varying])::text[]))),
    CONSTRAINT fed_meta_usas_db_total_obligated_amount_check CHECK (((total_obligated_amount IS NULL) OR (total_obligated_amount >= (0)::numeric))),
    CONSTRAINT fed_meta_usas_db_urgency_check CHECK (((urgency IS NULL) OR ((urgency)::text = ANY ((ARRAY['IMMEDIATE'::character varying, 'HIGH'::character varying, 'MEDIUM'::character varying, 'LOW'::character varying, 'NONE'::character varying, 'UNKNOWN'::character varying])::text[])))),
    CONSTRAINT fed_meta_usas_db_usas_direction_check CHECK (((usas_direction IS NULL) OR ((usas_direction)::text = ANY ((ARRAY['BULLISH'::character varying, 'BEARISH'::character varying, 'NEUTRAL'::character varying, 'MIXED'::character varying, 'UNCERTAIN'::character varying])::text[]))))
);


--
-- Name: fed_meta_usas_db_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.fed_meta_usas_db_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: fed_meta_usas_db_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.fed_meta_usas_db_id_seq OWNED BY public.fed_meta_usas_db.id;


--
-- Name: insider_meta_db; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.insider_meta_db (
    id bigint NOT NULL,
    run_id uuid NOT NULL,
    dec_id bigint,
    scraped_at timestamp with time zone DEFAULT now() NOT NULL,
    processed_at timestamp with time zone,
    record_status character varying(30) DEFAULT 'NEW'::character varying NOT NULL,
    scrape_origin character varying(20) DEFAULT 'HOURLY'::character varying NOT NULL,
    source_type character varying(30) NOT NULL,
    source_external_id character varying(255),
    source_url text NOT NULL,
    source_publisher character varying(255),
    source_published_at timestamp with time zone,
    source_credibility character varying(20),
    filing_id character varying(255),
    filing_type character varying(50),
    filing_url text,
    filing_date date,
    transaction_date date,
    event_date date,
    ticker character varying(10),
    ticker_resolution_status character varying(20) DEFAULT 'UNRESOLVED'::character varying NOT NULL,
    company_name character varying(255),
    entity_name character varying(255),
    person_name character varying(255),
    person_or_entity_type character varying(30),
    insider_role character varying(255),
    relationship_to_company text,
    event_category character varying(40) DEFAULT 'UNRESOLVED'::character varying NOT NULL,
    transaction_type character varying(40),
    transaction_code character varying(20),
    security_title character varying(255),
    transaction_shares numeric(20,4),
    transaction_price_per_share numeric(20,6),
    transaction_value numeric(20,2),
    shares_owned_after numeric(20,4),
    ownership_percent_before numeric(9,4),
    ownership_percent_after numeric(9,4),
    is_direct_ownership boolean,
    is_indirect_ownership boolean,
    is_purchase boolean,
    is_sale boolean,
    is_option_exercise boolean,
    is_planned_sale boolean,
    is_10b5_1_plan boolean,
    is_compensation_related boolean,
    is_gift_transfer boolean,
    is_automatic_transaction boolean,
    event_summary text,
    verified_facts text,
    interpretation text,
    unknowns_or_caveats text,
    connection_tags text[] DEFAULT '{}'::text[] NOT NULL,
    caution_tags text[] DEFAULT '{}'::text[] NOT NULL,
    related_entities text[] DEFAULT '{}'::text[] NOT NULL,
    evidence_links text[] DEFAULT '{}'::text[] NOT NULL,
    source_row_references bigint[] DEFAULT '{}'::bigint[] NOT NULL,
    materiality_level character varying(20),
    historical_anomaly_level character varying(20),
    ownership_change_significance character varying(20),
    governance_risk_level character varying(20),
    watchdog_risk_level character varying(20),
    legal_regulatory_risk_level character varying(20),
    connection_strength character varying(20),
    evidence_strength character varying(20),
    confidence_level character varying(20),
    analysis_version character varying(100),
    analysis_notes text,
    raw_payload jsonb DEFAULT '{}'::jsonb NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT insider_meta_db_confidence_level_check CHECK (((confidence_level IS NULL) OR ((confidence_level)::text = ANY ((ARRAY['HIGH'::character varying, 'MEDIUM'::character varying, 'LOW'::character varying, 'INSUFFICIENT'::character varying])::text[])))),
    CONSTRAINT insider_meta_db_connection_strength_check CHECK (((connection_strength IS NULL) OR ((connection_strength)::text = ANY ((ARRAY['HIGH'::character varying, 'MEDIUM'::character varying, 'LOW'::character varying, 'NONE'::character varying, 'UNKNOWN'::character varying, 'UNVERIFIABLE'::character varying])::text[])))),
    CONSTRAINT insider_meta_db_dec_origin_check CHECK (((((scrape_origin)::text = 'HOURLY'::text) AND (dec_id IS NULL)) OR (((scrape_origin)::text = 'DEC_SCRAPE'::text) AND (dec_id IS NOT NULL)))),
    CONSTRAINT insider_meta_db_event_category_check CHECK (((event_category)::text = ANY ((ARRAY['INSIDER_TRANSACTION'::character varying, 'OWNERSHIP_CHANGE'::character varying, 'INSTITUTIONAL_HOLDING'::character varying, 'GOVERNANCE_EVENT'::character varying, 'WATCHDOG_EVENT'::character varying, 'LEGAL_EVENT'::character varying, 'REGULATORY_EVENT'::character varying, 'CONNECTION_EVENT'::character varying, 'DISCLOSURE_EVENT'::character varying, 'OTHER'::character varying, 'UNRESOLVED'::character varying])::text[]))),
    CONSTRAINT insider_meta_db_evidence_strength_check CHECK (((evidence_strength IS NULL) OR ((evidence_strength)::text = ANY ((ARRAY['HIGH'::character varying, 'MEDIUM'::character varying, 'LOW'::character varying, 'INSUFFICIENT'::character varying])::text[])))),
    CONSTRAINT insider_meta_db_governance_risk_level_check CHECK (((governance_risk_level IS NULL) OR ((governance_risk_level)::text = ANY ((ARRAY['HIGH'::character varying, 'MEDIUM'::character varying, 'LOW'::character varying, 'NONE'::character varying, 'UNKNOWN'::character varying])::text[])))),
    CONSTRAINT insider_meta_db_historical_anomaly_level_check CHECK (((historical_anomaly_level IS NULL) OR ((historical_anomaly_level)::text = ANY ((ARRAY['HIGH'::character varying, 'MEDIUM'::character varying, 'LOW'::character varying, 'NONE'::character varying, 'UNKNOWN'::character varying, 'INSUFFICIENT_DATA'::character varying])::text[])))),
    CONSTRAINT insider_meta_db_legal_regulatory_risk_level_check CHECK (((legal_regulatory_risk_level IS NULL) OR ((legal_regulatory_risk_level)::text = ANY ((ARRAY['HIGH'::character varying, 'MEDIUM'::character varying, 'LOW'::character varying, 'NONE'::character varying, 'UNKNOWN'::character varying])::text[])))),
    CONSTRAINT insider_meta_db_materiality_level_check CHECK (((materiality_level IS NULL) OR ((materiality_level)::text = ANY ((ARRAY['HIGH'::character varying, 'MEDIUM'::character varying, 'LOW'::character varying, 'UNKNOWN'::character varying])::text[])))),
    CONSTRAINT insider_meta_db_ownership_change_significance_check CHECK (((ownership_change_significance IS NULL) OR ((ownership_change_significance)::text = ANY ((ARRAY['HIGH'::character varying, 'MEDIUM'::character varying, 'LOW'::character varying, 'NONE'::character varying, 'UNKNOWN'::character varying, 'INSUFFICIENT_DATA'::character varying])::text[])))),
    CONSTRAINT insider_meta_db_ownership_percent_after_check CHECK (((ownership_percent_after IS NULL) OR ((ownership_percent_after >= (0)::numeric) AND (ownership_percent_after <= (100)::numeric)))),
    CONSTRAINT insider_meta_db_ownership_percent_before_check CHECK (((ownership_percent_before IS NULL) OR ((ownership_percent_before >= (0)::numeric) AND (ownership_percent_before <= (100)::numeric)))),
    CONSTRAINT insider_meta_db_person_or_entity_type_check CHECK (((person_or_entity_type IS NULL) OR ((person_or_entity_type)::text = ANY ((ARRAY['OFFICER'::character varying, 'DIRECTOR'::character varying, 'TEN_PERCENT_OWNER'::character varying, 'EMPLOYEE'::character varying, 'INSTITUTION'::character varying, 'FUND'::character varying, 'TRUST'::character varying, 'FAMILY_MEMBER'::character varying, 'ENTITY'::character varying, 'GOVERNMENT_OFFICIAL'::character varying, 'OTHER'::character varying, 'UNKNOWN'::character varying])::text[])))),
    CONSTRAINT insider_meta_db_record_status_check CHECK (((record_status)::text = ANY ((ARRAY['NEW'::character varying, 'PROCESSING'::character varying, 'PROCESSED'::character varying, 'REPROCESS_NEEDED'::character varying, 'FAILED'::character varying, 'IGNORED'::character varying, 'STALE'::character varying])::text[]))),
    CONSTRAINT insider_meta_db_scrape_origin_check CHECK (((scrape_origin)::text = ANY ((ARRAY['HOURLY'::character varying, 'DEC_SCRAPE'::character varying])::text[]))),
    CONSTRAINT insider_meta_db_shares_owned_after_check CHECK (((shares_owned_after IS NULL) OR (shares_owned_after >= (0)::numeric))),
    CONSTRAINT insider_meta_db_source_credibility_check CHECK (((source_credibility IS NULL) OR ((source_credibility)::text = ANY ((ARRAY['HIGH'::character varying, 'MEDIUM'::character varying, 'LOW'::character varying, 'UNVERIFIABLE'::character varying])::text[])))),
    CONSTRAINT insider_meta_db_source_type_check CHECK (((source_type)::text = ANY ((ARRAY['SEC_FILING'::character varying, 'REGULATORY_FILING'::character varying, 'ISSUER_DISCLOSURE'::character varying, 'INSTITUTIONAL_FILING'::character varying, 'NEWS_ARTICLE'::character varying, 'WATCHDOG_REPORT'::character varying, 'LEGAL_RECORD'::character varying, 'GOVERNANCE_RECORD'::character varying, 'OTHER'::character varying])::text[]))),
    CONSTRAINT insider_meta_db_ticker_resolution_status_check CHECK (((ticker_resolution_status)::text = ANY ((ARRAY['RESOLVED'::character varying, 'UNRESOLVED'::character varying, 'UNCERTAIN'::character varying, 'NOT_APPLICABLE'::character varying])::text[]))),
    CONSTRAINT insider_meta_db_transaction_price_check CHECK (((transaction_price_per_share IS NULL) OR (transaction_price_per_share >= (0)::numeric))),
    CONSTRAINT insider_meta_db_transaction_shares_check CHECK (((transaction_shares IS NULL) OR (transaction_shares >= (0)::numeric))),
    CONSTRAINT insider_meta_db_transaction_type_check CHECK (((transaction_type IS NULL) OR ((transaction_type)::text = ANY ((ARRAY['PURCHASE'::character varying, 'SALE'::character varying, 'OPTION_EXERCISE'::character varying, 'OPTION_GRANT'::character varying, 'AWARD'::character varying, 'CONVERSION'::character varying, 'GIFT'::character varying, 'TRANSFER'::character varying, 'TAX_WITHHOLDING'::character varying, 'AUTOMATIC_TRANSACTION'::character varying, 'OTHER'::character varying, 'UNKNOWN'::character varying])::text[])))),
    CONSTRAINT insider_meta_db_transaction_value_check CHECK (((transaction_value IS NULL) OR (transaction_value >= (0)::numeric))),
    CONSTRAINT insider_meta_db_watchdog_risk_level_check CHECK (((watchdog_risk_level IS NULL) OR ((watchdog_risk_level)::text = ANY ((ARRAY['HIGH'::character varying, 'MEDIUM'::character varying, 'LOW'::character varying, 'NONE'::character varying, 'UNKNOWN'::character varying])::text[]))))
);


--
-- Name: insider_meta_db_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.insider_meta_db_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: insider_meta_db_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.insider_meta_db_id_seq OWNED BY public.insider_meta_db.id;


--
-- Name: public_meta_db; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.public_meta_db (
    id bigint NOT NULL,
    run_id uuid NOT NULL,
    scraped_at timestamp with time zone DEFAULT now() NOT NULL,
    processed_at timestamp with time zone,
    record_status character varying(30) DEFAULT 'NEW'::character varying NOT NULL,
    scrape_origin character varying(20) DEFAULT 'HOURLY'::character varying NOT NULL,
    dec_id bigint,
    platform character varying(100) NOT NULL,
    source_type character varying(30) NOT NULL,
    source_external_id character varying(255),
    source_url text NOT NULL,
    source_publisher character varying(255),
    author_name character varying(255),
    author_handle character varying(255),
    post_date timestamp with time zone,
    ticker character varying(10),
    entity_name character varying(255),
    sector_theme text[] DEFAULT '{}'::text[] NOT NULL,
    narrative_theme text[] DEFAULT '{}'::text[] NOT NULL,
    post_quote text NOT NULL,
    additional_quote text,
    evidence_links text[] DEFAULT '{}'::text[] NOT NULL,
    platform_responses jsonb DEFAULT '{}'::jsonb NOT NULL,
    pr_comments_count integer,
    pr_response_direction character varying(30),
    pr_summary text,
    platform_distribution_status character varying(30),
    content_freshness_status character varying(30),
    content_classification character varying(30),
    post_summary text,
    author_credibility character varying(20),
    post_credibility character varying(20),
    ticker_resolution_status character varying(20) DEFAULT 'UNRESOLVED'::character varying NOT NULL,
    impact_direction character varying(20),
    public_sentiment_direction character varying(20),
    attention_state character varying(20),
    retail_herd_risk character varying(20),
    manipulation_risk character varying(20),
    evidence_strength character varying(20),
    urgency character varying(20),
    analyst_consensus_direction character varying(20),
    analyst_firm character varying(255),
    analyst_name character varying(255),
    analyst_action character varying(100),
    analyst_price_target numeric(14,2),
    analyst_action_date timestamp with time zone,
    analysis_version character varying(100),
    analysis_notes text,
    raw_payload jsonb DEFAULT '{}'::jsonb NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT public_meta_db_analyst_consensus_direction_check CHECK (((analyst_consensus_direction IS NULL) OR ((analyst_consensus_direction)::text = ANY ((ARRAY['BULLISH'::character varying, 'BEARISH'::character varying, 'NEUTRAL'::character varying, 'MIXED'::character varying, 'UNCERTAIN'::character varying])::text[])))),
    CONSTRAINT public_meta_db_analyst_price_target_check CHECK (((analyst_price_target IS NULL) OR (analyst_price_target >= (0)::numeric))),
    CONSTRAINT public_meta_db_attention_state_check CHECK (((attention_state IS NULL) OR ((attention_state)::text = ANY ((ARRAY['EMERGING'::character varying, 'ACCELERATING'::character varying, 'BROADENING'::character varying, 'CROWDED'::character varying, 'FADING'::character varying, 'STABLE'::character varying, 'UNKNOWN'::character varying])::text[])))),
    CONSTRAINT public_meta_db_content_classification_check CHECK (((content_classification IS NULL) OR ((content_classification)::text = ANY ((ARRAY['NEWS'::character varying, 'OPINION'::character varying, 'RUMOR'::character varying, 'ANALYSIS'::character varying, 'PROMOTION'::character varying, 'DISCLOSURE'::character varying, 'EARNINGS_REACTION'::character varying, 'MARKET_COMMENTARY'::character varying, 'OTHER'::character varying, 'UNKNOWN'::character varying])::text[])))),
    CONSTRAINT public_meta_db_content_freshness_status_check CHECK (((content_freshness_status IS NULL) OR ((content_freshness_status)::text = ANY ((ARRAY['FRESH'::character varying, 'RECENT'::character varying, 'AGING'::character varying, 'STALE'::character varying, 'UNKNOWN'::character varying])::text[])))),
    CONSTRAINT public_meta_db_dec_origin_check CHECK (((((scrape_origin)::text = 'HOURLY'::text) AND (dec_id IS NULL)) OR (((scrape_origin)::text = 'DEC_SCRAPE'::text) AND (dec_id IS NOT NULL)))),
    CONSTRAINT public_meta_db_evidence_strength_check CHECK (((evidence_strength IS NULL) OR ((evidence_strength)::text = ANY ((ARRAY['HIGH'::character varying, 'MEDIUM'::character varying, 'LOW'::character varying, 'INSUFFICIENT'::character varying])::text[])))),
    CONSTRAINT public_meta_db_impact_direction_check CHECK (((impact_direction IS NULL) OR ((impact_direction)::text = ANY ((ARRAY['BULLISH'::character varying, 'BEARISH'::character varying, 'NEUTRAL'::character varying, 'MIXED'::character varying, 'UNCERTAIN'::character varying])::text[])))),
    CONSTRAINT public_meta_db_manipulation_risk_check CHECK (((manipulation_risk IS NULL) OR ((manipulation_risk)::text = ANY ((ARRAY['HIGH'::character varying, 'MEDIUM'::character varying, 'LOW'::character varying, 'UNKNOWN'::character varying])::text[])))),
    CONSTRAINT public_meta_db_platform_distribution_status_check CHECK (((platform_distribution_status IS NULL) OR ((platform_distribution_status)::text = ANY ((ARRAY['NICHE'::character varying, 'CONCENTRATED'::character varying, 'BROADENING'::character varying, 'DIFFUSE'::character varying, 'CROSS_PLATFORM'::character varying, 'UNKNOWN'::character varying, 'INSUFFICIENT_DATA'::character varying])::text[])))),
    CONSTRAINT public_meta_db_pr_comments_count_check CHECK (((pr_comments_count IS NULL) OR (pr_comments_count >= 0))),
    CONSTRAINT public_meta_db_pr_response_direction_check CHECK (((pr_response_direction IS NULL) OR ((pr_response_direction)::text = ANY ((ARRAY['POSITIVE'::character varying, 'NEGATIVE'::character varying, 'MIXED'::character varying, 'NEUTRAL'::character varying, 'INSUFFICIENT_DATA'::character varying])::text[])))),
    CONSTRAINT public_meta_db_public_sentiment_direction_check CHECK (((public_sentiment_direction IS NULL) OR ((public_sentiment_direction)::text = ANY ((ARRAY['BULLISH'::character varying, 'BEARISH'::character varying, 'NEUTRAL'::character varying, 'MIXED'::character varying, 'UNCERTAIN'::character varying])::text[])))),
    CONSTRAINT public_meta_db_record_status_check CHECK (((record_status)::text = ANY ((ARRAY['NEW'::character varying, 'PROCESSING'::character varying, 'PROCESSED'::character varying, 'REPROCESS_NEEDED'::character varying, 'FAILED'::character varying, 'IGNORED'::character varying, 'STALE'::character varying])::text[]))),
    CONSTRAINT public_meta_db_retail_herd_risk_check CHECK (((retail_herd_risk IS NULL) OR ((retail_herd_risk)::text = ANY ((ARRAY['HIGH'::character varying, 'MEDIUM'::character varying, 'LOW'::character varying, 'UNKNOWN'::character varying])::text[])))),
    CONSTRAINT public_meta_db_scrape_origin_check CHECK (((scrape_origin)::text = ANY ((ARRAY['HOURLY'::character varying, 'DEC_SCRAPE'::character varying])::text[]))),
    CONSTRAINT public_meta_db_source_type_check CHECK (((source_type)::text = ANY ((ARRAY['SOCIAL_POST'::character varying, 'NEWS_ARTICLE'::character varying, 'PRESS_RELEASE'::character varying, 'ANALYST_NOTE'::character varying, 'FORUM_POST'::character varying, 'COMMUNITY_POST'::character varying, 'BLOG_POST'::character varying, 'VIDEO_POST'::character varying, 'PODCAST'::character varying, 'OTHER'::character varying])::text[]))),
    CONSTRAINT public_meta_db_ticker_resolution_status_check CHECK (((ticker_resolution_status)::text = ANY ((ARRAY['RESOLVED'::character varying, 'UNRESOLVED'::character varying, 'UNCERTAIN'::character varying, 'NOT_APPLICABLE'::character varying])::text[]))),
    CONSTRAINT public_meta_db_urgency_check CHECK (((urgency IS NULL) OR ((urgency)::text = ANY ((ARRAY['HIGH'::character varying, 'MEDIUM'::character varying, 'LOW'::character varying, 'NONE'::character varying, 'UNKNOWN'::character varying])::text[]))))
);


--
-- Name: public_meta_db_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.public_meta_db_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: public_meta_db_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.public_meta_db_id_seq OWNED BY public.public_meta_db.id;


--
-- Name: runs; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.runs (
    run_id uuid NOT NULL,
    started_at timestamp with time zone DEFAULT now() NOT NULL,
    last_activity_at timestamp with time zone DEFAULT now() NOT NULL,
    completed_at timestamp with time zone,
    window_start timestamp with time zone NOT NULL,
    window_end timestamp with time zone NOT NULL,
    status character varying(30) DEFAULT 'STARTED'::character varying NOT NULL,
    report_coverage_status character varying(40) DEFAULT 'WAITING'::character varying NOT NULL,
    received_report_ais text[] DEFAULT '{}'::text[] NOT NULL,
    missing_or_unusable_report_ais text[] DEFAULT '{}'::text[] NOT NULL,
    degraded_reason text,
    prompt_version character varying(100),
    strategy_version character varying(100),
    analysis_version character varying(100),
    fedmeta_datareport_path text,
    publicmeta_datareport_path text,
    timelymeta_datareport_path text,
    insidermeta_datareport_path text,
    metaconsensus_datareport_path text,
    final_outcome character varying(40),
    rocketchat_delivery_attempted_at timestamp with time zone,
    rocketchat_delivery_status character varying(30),
    rocketchat_error text,
    retry_count integer DEFAULT 0 NOT NULL,
    error_message text,
    notes text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT runs_final_outcome_check CHECK (((final_outcome IS NULL) OR ((final_outcome)::text = ANY ((ARRAY['SIGNALS_POSTED'::character varying, 'NO_SIGNALS_POSTED'::character varying, 'DEGRADED_SIGNALS_POSTED'::character varying, 'INSUFFICIENT_DATA_NOTICE_POSTED'::character varying, 'FAILURE_NOTICE_POSTED'::character varying, 'ROCKETCHAT_DELIVERY_FAILED'::character varying])::text[])))),
    CONSTRAINT runs_report_coverage_status_check CHECK (((report_coverage_status)::text = ANY ((ARRAY['WAITING'::character varying, 'COMPLETE_4_OF_4'::character varying, 'DEGRADED_3_OF_4'::character varying, 'DEGRADED_2_OF_4'::character varying, 'INSUFFICIENT_DATA_4_OF_4'::character varying, 'INSUFFICIENT_DATA_PARTIAL'::character varying, 'FAILED_NO_USABLE_REPORTS'::character varying])::text[]))),
    CONSTRAINT runs_retry_count_check CHECK ((retry_count >= 0)),
    CONSTRAINT runs_rocketchat_delivery_status_check CHECK (((rocketchat_delivery_status IS NULL) OR ((rocketchat_delivery_status)::text = ANY ((ARRAY['PENDING'::character varying, 'SENT'::character varying, 'FAILED'::character varying, 'RETRYING'::character varying])::text[])))),
    CONSTRAINT runs_status_check CHECK (((status)::text = ANY ((ARRAY['STARTED'::character varying, 'WAITING_FOR_REPORTS'::character varying, 'RUNNING'::character varying, 'RESEARCHING'::character varying, 'SCORING'::character varying, 'TECHNICAL_ANALYSIS'::character varying, 'SIGNAL_READY'::character varying, 'COMPLETE'::character varying, 'DEGRADED'::character varying, 'INSUFFICIENT_DATA'::character varying, 'FAILED'::character varying, 'CANCELLED'::character varying])::text[]))),
    CONSTRAINT runs_window_order_check CHECK ((window_end > window_start))
);


--
-- Name: shared_brain; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.shared_brain (
    brain_id bigint NOT NULL,
    run_id uuid NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    source_ai character varying(30) NOT NULL,
    brain_type character varying(30) NOT NULL,
    status character varying(20) DEFAULT 'ACTIVE'::character varying NOT NULL,
    title character varying(500) NOT NULL,
    content text NOT NULL,
    confidence_level character varying(20) DEFAULT 'MEDIUM'::character varying NOT NULL,
    related_tickers text[] DEFAULT '{}'::text[] NOT NULL,
    related_entities text[] DEFAULT '{}'::text[] NOT NULL,
    related_sectors text[] DEFAULT '{}'::text[] NOT NULL,
    related_dec_ids bigint[] DEFAULT '{}'::bigint[] NOT NULL,
    evidence_references jsonb DEFAULT '{}'::jsonb NOT NULL,
    source_table_references jsonb DEFAULT '{}'::jsonb NOT NULL,
    evidence_links text[] DEFAULT '{}'::text[] NOT NULL,
    valid_from timestamp with time zone DEFAULT now() NOT NULL,
    expires_at timestamp with time zone,
    last_reviewed_at timestamp with time zone,
    analysis_version character varying(100),
    notes text,
    CONSTRAINT shared_brain_brain_type_check CHECK (((brain_type)::text = ANY ((ARRAY['ENTITY_RESOLUTION'::character varying, 'PATTERN'::character varying, 'CONVERGENCE'::character varying, 'CATALYST'::character varying, 'CONTRADICTION'::character varying, 'SECTOR_THEME'::character varying, 'RISK_FLAG'::character varying, 'OUTCOME_LESSON'::character varying, 'RESEARCH_NOTE'::character varying])::text[]))),
    CONSTRAINT shared_brain_confidence_level_check CHECK (((confidence_level)::text = ANY ((ARRAY['HIGH'::character varying, 'MEDIUM'::character varying, 'LOW'::character varying, 'INSUFFICIENT'::character varying])::text[]))),
    CONSTRAINT shared_brain_expiry_check CHECK (((expires_at IS NULL) OR (expires_at > valid_from))),
    CONSTRAINT shared_brain_reviewed_at_check CHECK (((last_reviewed_at IS NULL) OR (last_reviewed_at >= created_at))),
    CONSTRAINT shared_brain_source_ai_check CHECK (((source_ai)::text = ANY ((ARRAY['FED_META'::character varying, 'PUBLIC_META'::character varying, 'TIMELY_META'::character varying, 'INSIDER_META'::character varying, 'META_CONSENSUS'::character varying, 'ADMIN'::character varying, 'SYSTEM'::character varying])::text[]))),
    CONSTRAINT shared_brain_status_check CHECK (((status)::text = ANY ((ARRAY['ACTIVE'::character varying, 'SUPERSEDED'::character varying, 'EXPIRED'::character varying, 'ARCHIVED'::character varying])::text[])))
);


--
-- Name: shared_brain_brain_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.shared_brain_brain_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: shared_brain_brain_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.shared_brain_brain_id_seq OWNED BY public.shared_brain.brain_id;


--
-- Name: timely_meta_db; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.timely_meta_db (
    id bigint NOT NULL,
    run_id uuid NOT NULL,
    dec_id bigint,
    scraped_at timestamp with time zone DEFAULT now() NOT NULL,
    processed_at timestamp with time zone,
    record_status character varying(30) DEFAULT 'NEW'::character varying NOT NULL,
    scrape_origin character varying(20) DEFAULT 'HOURLY'::character varying NOT NULL,
    source_type character varying(40) NOT NULL,
    source_name character varying(255),
    source_url text NOT NULL,
    source_external_id character varying(255),
    source_published_at timestamp with time zone,
    source_credibility character varying(20),
    ticker character varying(10),
    entity_name character varying(255) NOT NULL,
    ticker_resolution_status character varying(20) DEFAULT 'UNRESOLVED'::character varying NOT NULL,
    event_type character varying(40) NOT NULL,
    event_subtype character varying(100),
    event_date timestamp with time zone,
    event_date_status character varying(20) DEFAULT 'UNKNOWN'::character varying NOT NULL,
    event_timezone character varying(100),
    event_title text,
    event_summary text,
    event_details text,
    is_confirmed boolean,
    is_estimated boolean DEFAULT false NOT NULL,
    is_completed boolean DEFAULT false NOT NULL,
    is_cancelled boolean DEFAULT false NOT NULL,
    is_delayed boolean DEFAULT false NOT NULL,
    prior_event_date timestamp with time zone,
    updated_event_date timestamp with time zone,
    related_entities text[] DEFAULT '{}'::text[] NOT NULL,
    related_tickers text[] DEFAULT '{}'::text[] NOT NULL,
    sector_theme text[] DEFAULT '{}'::text[] NOT NULL,
    event_materiality character varying(20),
    catalyst_type character varying(30),
    catalyst_relevance character varying(20),
    timely_direction character varying(20),
    urgency character varying(20),
    evidence_strength character varying(20),
    confidence_level character varying(20),
    risk_flags text[] DEFAULT '{}'::text[] NOT NULL,
    caution_tags text[] DEFAULT '{}'::text[] NOT NULL,
    evidence_links text[] DEFAULT '{}'::text[] NOT NULL,
    analysis_version character varying(100),
    analysis_notes text,
    raw_payload jsonb DEFAULT '{}'::jsonb NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT timely_meta_db_catalyst_relevance_check CHECK (((catalyst_relevance IS NULL) OR ((catalyst_relevance)::text = ANY ((ARRAY['HIGH'::character varying, 'MEDIUM'::character varying, 'LOW'::character varying, 'NONE'::character varying, 'UNKNOWN'::character varying])::text[])))),
    CONSTRAINT timely_meta_db_catalyst_type_check CHECK (((catalyst_type IS NULL) OR ((catalyst_type)::text = ANY ((ARRAY['POSITIVE'::character varying, 'NEGATIVE'::character varying, 'MIXED'::character varying, 'NEUTRAL'::character varying, 'UNCERTAIN'::character varying])::text[])))),
    CONSTRAINT timely_meta_db_confidence_level_check CHECK (((confidence_level IS NULL) OR ((confidence_level)::text = ANY ((ARRAY['HIGH'::character varying, 'MEDIUM'::character varying, 'LOW'::character varying, 'INSUFFICIENT'::character varying])::text[])))),
    CONSTRAINT timely_meta_db_dec_origin_check CHECK (((((scrape_origin)::text = 'HOURLY'::text) AND (dec_id IS NULL)) OR (((scrape_origin)::text = 'DEC_SCRAPE'::text) AND (dec_id IS NOT NULL)))),
    CONSTRAINT timely_meta_db_event_date_logic_check CHECK (((NOT is_cancelled) OR ((event_date_status)::text = 'CANCELLED'::text))),
    CONSTRAINT timely_meta_db_event_date_status_check CHECK (((event_date_status)::text = ANY ((ARRAY['CONFIRMED'::character varying, 'ESTIMATED'::character varying, 'TENTATIVE'::character varying, 'DELAYED'::character varying, 'CANCELLED'::character varying, 'COMPLETED'::character varying, 'UNKNOWN'::character varying])::text[]))),
    CONSTRAINT timely_meta_db_event_date_update_logic_check CHECK (((updated_event_date IS NULL) OR (prior_event_date IS NOT NULL))),
    CONSTRAINT timely_meta_db_event_materiality_check CHECK (((event_materiality IS NULL) OR ((event_materiality)::text = ANY ((ARRAY['HIGH'::character varying, 'MEDIUM'::character varying, 'LOW'::character varying, 'UNKNOWN'::character varying])::text[])))),
    CONSTRAINT timely_meta_db_event_type_check CHECK (((event_type)::text = ANY ((ARRAY['EARNINGS_DATE'::character varying, 'EARNINGS_RELEASE'::character varying, 'EARNINGS_CALL'::character varying, 'GUIDANCE_UPDATE'::character varying, 'INVESTOR_DAY'::character varying, 'CONFERENCE_PRESENTATION'::character varying, 'PRODUCT_LAUNCH'::character varying, 'PRODUCT_EVENT'::character varying, 'PARTNERSHIP_EVENT'::character varying, 'CUSTOMER_EVENT'::character varying, 'MANAGEMENT_EVENT'::character varying, 'EXECUTIVE_EVENT'::character varying, 'SHAREHOLDER_MEETING'::character varying, 'SHAREHOLDER_VOTE'::character varying, 'MERGER_DEADLINE'::character varying, 'ACQUISITION_CLOSING'::character varying, 'SPINOFF_EVENT'::character varying, 'RESTRUCTURING_EVENT'::character varying, 'DEBT_EVENT'::character varying, 'EQUITY_OFFERING'::character varying, 'BUYBACK_EVENT'::character varying, 'DIVIDEND_EVENT'::character varying, 'LEGAL_EVENT'::character varying, 'REGULATORY_EVENT'::character varying, 'CONTRACT_EVENT'::character varying, 'CONFERENCE_EVENT'::character varying, 'MACRO_EVENT'::character varying, 'OTHER'::character varying])::text[]))),
    CONSTRAINT timely_meta_db_evidence_strength_check CHECK (((evidence_strength IS NULL) OR ((evidence_strength)::text = ANY ((ARRAY['HIGH'::character varying, 'MEDIUM'::character varying, 'LOW'::character varying, 'INSUFFICIENT'::character varying])::text[])))),
    CONSTRAINT timely_meta_db_record_status_check CHECK (((record_status)::text = ANY ((ARRAY['NEW'::character varying, 'PROCESSING'::character varying, 'PROCESSED'::character varying, 'REPROCESS_NEEDED'::character varying, 'FAILED'::character varying, 'IGNORED'::character varying, 'STALE'::character varying])::text[]))),
    CONSTRAINT timely_meta_db_scrape_origin_check CHECK (((scrape_origin)::text = ANY ((ARRAY['HOURLY'::character varying, 'DEC_SCRAPE'::character varying])::text[]))),
    CONSTRAINT timely_meta_db_source_credibility_check CHECK (((source_credibility IS NULL) OR ((source_credibility)::text = ANY ((ARRAY['HIGH'::character varying, 'MEDIUM'::character varying, 'LOW'::character varying, 'UNVERIFIABLE'::character varying])::text[])))),
    CONSTRAINT timely_meta_db_ticker_resolution_status_check CHECK (((ticker_resolution_status)::text = ANY ((ARRAY['RESOLVED'::character varying, 'UNRESOLVED'::character varying, 'UNCERTAIN'::character varying, 'NOT_APPLICABLE'::character varying])::text[]))),
    CONSTRAINT timely_meta_db_timely_direction_check CHECK (((timely_direction IS NULL) OR ((timely_direction)::text = ANY ((ARRAY['BULLISH'::character varying, 'BEARISH'::character varying, 'NEUTRAL'::character varying, 'MIXED'::character varying, 'UNCERTAIN'::character varying])::text[])))),
    CONSTRAINT timely_meta_db_urgency_check CHECK (((urgency IS NULL) OR ((urgency)::text = ANY ((ARRAY['IMMEDIATE'::character varying, 'HIGH'::character varying, 'MEDIUM'::character varying, 'LOW'::character varying, 'NONE'::character varying, 'UNKNOWN'::character varying])::text[]))))
);


--
-- Name: timely_meta_db_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.timely_meta_db_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: timely_meta_db_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.timely_meta_db_id_seq OWNED BY public.timely_meta_db.id;


--
-- Name: workflow_events; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.workflow_events (
    event_id bigint NOT NULL,
    run_id uuid NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    event_type character varying(60) NOT NULL,
    entity_type character varying(50),
    entity_id bigint,
    actor_type character varying(30) NOT NULL,
    actor_name character varying(100),
    event_status character varying(20) DEFAULT 'SUCCESS'::character varying NOT NULL,
    message text,
    event_payload jsonb DEFAULT '{}'::jsonb NOT NULL,
    CONSTRAINT workflow_events_actor_type_check CHECK (((actor_type)::text = ANY ((ARRAY['N8N'::character varying, 'ORCHESTRATOR'::character varying, 'SCRAPER'::character varying, 'AI_WORKFLOW'::character varying, 'META_CONSENSUS'::character varying, 'FED_META'::character varying, 'PUBLIC_META'::character varying, 'TIMELY_META'::character varying, 'INSIDER_META'::character varying, 'TECHNICAL_ANALYSIS'::character varying, 'SYSTEM'::character varying, 'ADMIN'::character varying])::text[]))),
    CONSTRAINT workflow_events_entity_id_requires_type_check CHECK (((entity_id IS NULL) OR (entity_type IS NOT NULL))),
    CONSTRAINT workflow_events_entity_type_check CHECK (((entity_type IS NULL) OR ((entity_type)::text = ANY ((ARRAY['RUN'::character varying, 'PUBLIC_META_RECORD'::character varying, 'TIMELY_META_RECORD'::character varying, 'INSIDER_META_RECORD'::character varying, 'FED_META_RECORD'::character varying, 'FED_META_SEC_RECORD'::character varying, 'FED_META_COT_RECORD'::character varying, 'FED_META_USAS_RECORD'::character varying, 'DEC'::character varying, 'CANDIDATE'::character varying, 'SHARED_BRAIN_ENTRY'::character varying, 'DATAREPORT'::character varying, 'TECHNICAL_ANALYSIS'::character varying, 'ROCKETCHAT'::character varying])::text[])))),
    CONSTRAINT workflow_events_event_status_check CHECK (((event_status)::text = ANY ((ARRAY['STARTED'::character varying, 'SUCCESS'::character varying, 'FAILED'::character varying, 'SKIPPED'::character varying, 'RETRYING'::character varying, 'CANCELLED'::character varying])::text[]))),
    CONSTRAINT workflow_events_event_type_check CHECK (((event_type)::text = ANY ((ARRAY['RUN_STARTED'::character varying, 'RUN_STATUS_UPDATED'::character varying, 'RUN_FINALIZED'::character varying, 'RUN_CANCELLED'::character varying, 'SCRAPE_STARTED'::character varying, 'SCRAPE_COMPLETED'::character varying, 'SCRAPE_FAILED'::character varying, 'RECORDS_CLAIMED'::character varying, 'RECORDS_RELEASED'::character varying, 'AGENT_PROCESSING_STARTED'::character varying, 'AGENT_PROCESSING_COMPLETED'::character varying, 'AGENT_PROCESSING_FAILED'::character varying, 'DATAREPORT_STARTED'::character varying, 'DATAREPORT_SAVED'::character varying, 'DATAREPORT_FAILED'::character varying, 'CANDIDATE_CREATED'::character varying, 'CANDIDATE_UPDATED'::character varying, 'CANDIDATE_STATUS_UPDATED'::character varying, 'DEC_CREATED'::character varying, 'DEC_ASSIGNED'::character varying, 'DEC_STARTED'::character varying, 'DEC_COMPLETED'::character varying, 'DEC_VALIDATED'::character varying, 'DEC_REJECTED'::character varying, 'DEC_FOLLOW_UP_REQUIRED'::character varying, 'DEC_FAILED'::character varying, 'DEC_CANCELLED'::character varying, 'SCORING_STARTED'::character varying, 'SCORES_FROZEN'::character varying, 'SCORING_FAILED'::character varying, 'TECHNICAL_ANALYSIS_STARTED'::character varying, 'TECHNICAL_ANALYSIS_COMPLETED'::character varying, 'TECHNICAL_ANALYSIS_FAILED'::character varying, 'SHARED_BRAIN_CREATED'::character varying, 'SHARED_BRAIN_UPDATED'::character varying, 'SHARED_BRAIN_ARCHIVED'::character varying, 'ROCKETCHAT_DELIVERY_STARTED'::character varying, 'ROCKETCHAT_DELIVERY_COMPLETED'::character varying, 'ROCKETCHAT_DELIVERY_FAILED'::character varying, 'WORKFLOW_RETRY'::character varying, 'WORKFLOW_FAILED'::character varying, 'MANUAL_INTERVENTION'::character varying])::text[])))
);


--
-- Name: workflow_events_event_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.workflow_events_event_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: workflow_events_event_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.workflow_events_event_id_seq OWNED BY public.workflow_events.event_id;


--
-- Name: candidacy_slate id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.candidacy_slate ALTER COLUMN id SET DEFAULT nextval('public.candidacy_slate_id_seq'::regclass);


--
-- Name: directed_event_catalysts dec_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.directed_event_catalysts ALTER COLUMN dec_id SET DEFAULT nextval('public.directed_event_catalysts_dec_id_seq'::regclass);


--
-- Name: fed_meta_cot_db id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.fed_meta_cot_db ALTER COLUMN id SET DEFAULT nextval('public.fed_meta_cot_db_id_seq'::regclass);


--
-- Name: fed_meta_db id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.fed_meta_db ALTER COLUMN id SET DEFAULT nextval('public.fed_meta_db_id_seq'::regclass);


--
-- Name: fed_meta_sec_db id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.fed_meta_sec_db ALTER COLUMN id SET DEFAULT nextval('public.fed_meta_sec_db_id_seq'::regclass);


--
-- Name: fed_meta_usas_db id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.fed_meta_usas_db ALTER COLUMN id SET DEFAULT nextval('public.fed_meta_usas_db_id_seq'::regclass);


--
-- Name: insider_meta_db id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.insider_meta_db ALTER COLUMN id SET DEFAULT nextval('public.insider_meta_db_id_seq'::regclass);


--
-- Name: public_meta_db id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.public_meta_db ALTER COLUMN id SET DEFAULT nextval('public.public_meta_db_id_seq'::regclass);


--
-- Name: shared_brain brain_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.shared_brain ALTER COLUMN brain_id SET DEFAULT nextval('public.shared_brain_brain_id_seq'::regclass);


--
-- Name: timely_meta_db id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.timely_meta_db ALTER COLUMN id SET DEFAULT nextval('public.timely_meta_db_id_seq'::regclass);


--
-- Name: workflow_events event_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.workflow_events ALTER COLUMN event_id SET DEFAULT nextval('public.workflow_events_event_id_seq'::regclass);


--
-- Name: candidacy_slate candidacy_slate_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.candidacy_slate
    ADD CONSTRAINT candidacy_slate_pkey PRIMARY KEY (id);


--
-- Name: directed_event_catalysts directed_event_catalysts_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.directed_event_catalysts
    ADD CONSTRAINT directed_event_catalysts_pkey PRIMARY KEY (dec_id);


--
-- Name: fed_meta_cot_db fed_meta_cot_db_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.fed_meta_cot_db
    ADD CONSTRAINT fed_meta_cot_db_pkey PRIMARY KEY (id);


--
-- Name: fed_meta_cot_db fed_meta_cot_db_report_deduplication; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.fed_meta_cot_db
    ADD CONSTRAINT fed_meta_cot_db_report_deduplication UNIQUE (report_date, market_name, report_type);


--
-- Name: fed_meta_db fed_meta_db_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.fed_meta_db
    ADD CONSTRAINT fed_meta_db_pkey PRIMARY KEY (id);


--
-- Name: fed_meta_sec_db fed_meta_sec_db_accession_number_unique; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.fed_meta_sec_db
    ADD CONSTRAINT fed_meta_sec_db_accession_number_unique UNIQUE (accession_number);


--
-- Name: fed_meta_sec_db fed_meta_sec_db_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.fed_meta_sec_db
    ADD CONSTRAINT fed_meta_sec_db_pkey PRIMARY KEY (id);


--
-- Name: fed_meta_usas_db fed_meta_usas_db_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.fed_meta_usas_db
    ADD CONSTRAINT fed_meta_usas_db_pkey PRIMARY KEY (id);


--
-- Name: insider_meta_db insider_meta_db_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.insider_meta_db
    ADD CONSTRAINT insider_meta_db_pkey PRIMARY KEY (id);


--
-- Name: insider_meta_db insider_meta_db_source_deduplication; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.insider_meta_db
    ADD CONSTRAINT insider_meta_db_source_deduplication UNIQUE (run_id, source_url);


--
-- Name: public_meta_db public_meta_db_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.public_meta_db
    ADD CONSTRAINT public_meta_db_pkey PRIMARY KEY (id);


--
-- Name: public_meta_db public_meta_db_source_deduplication; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.public_meta_db
    ADD CONSTRAINT public_meta_db_source_deduplication UNIQUE (platform, source_external_id);


--
-- Name: runs runs_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.runs
    ADD CONSTRAINT runs_pkey PRIMARY KEY (run_id);


--
-- Name: shared_brain shared_brain_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.shared_brain
    ADD CONSTRAINT shared_brain_pkey PRIMARY KEY (brain_id);


--
-- Name: timely_meta_db timely_meta_db_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.timely_meta_db
    ADD CONSTRAINT timely_meta_db_pkey PRIMARY KEY (id);


--
-- Name: timely_meta_db timely_meta_db_source_deduplication; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.timely_meta_db
    ADD CONSTRAINT timely_meta_db_source_deduplication UNIQUE (run_id, source_url);


--
-- Name: workflow_events workflow_events_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.workflow_events
    ADD CONSTRAINT workflow_events_pkey PRIMARY KEY (event_id);


--
-- Name: idx_candidacy_slate_candidate_status; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_candidacy_slate_candidate_status ON public.candidacy_slate USING btree (candidate_status);


--
-- Name: idx_candidacy_slate_categories_aligned_gin; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_candidacy_slate_categories_aligned_gin ON public.candidacy_slate USING gin (categories_aligned);


--
-- Name: idx_candidacy_slate_entity_name; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_candidacy_slate_entity_name ON public.candidacy_slate USING btree (entity_name) WHERE (entity_name IS NOT NULL);


--
-- Name: idx_candidacy_slate_final_selection_status; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_candidacy_slate_final_selection_status ON public.candidacy_slate USING btree (final_selection_status);


--
-- Name: idx_candidacy_slate_metas_aligned_gin; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_candidacy_slate_metas_aligned_gin ON public.candidacy_slate USING gin (metas_aligned);


--
-- Name: idx_candidacy_slate_run_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_candidacy_slate_run_id ON public.candidacy_slate USING btree (run_id);


--
-- Name: idx_candidacy_slate_score_status; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_candidacy_slate_score_status ON public.candidacy_slate USING btree (score_status);


--
-- Name: idx_candidacy_slate_source_dec_ids_gin; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_candidacy_slate_source_dec_ids_gin ON public.candidacy_slate USING gin (source_dec_ids);


--
-- Name: idx_candidacy_slate_stock_riser_score; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_candidacy_slate_stock_riser_score ON public.candidacy_slate USING btree (stock_riser_score DESC) WHERE (stock_riser_score IS NOT NULL);


--
-- Name: idx_candidacy_slate_technical_analysis_status; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_candidacy_slate_technical_analysis_status ON public.candidacy_slate USING btree (technical_analysis_status);


--
-- Name: idx_candidacy_slate_technical_output_gin; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_candidacy_slate_technical_output_gin ON public.candidacy_slate USING gin (technical_analysis_output);


--
-- Name: idx_candidacy_slate_ticker; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_candidacy_slate_ticker ON public.candidacy_slate USING btree (ticker) WHERE (ticker IS NOT NULL);


--
-- Name: idx_directed_event_catalysts_assigned_ai_status; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_directed_event_catalysts_assigned_ai_status ON public.directed_event_catalysts USING btree (assigned_ai, status);


--
-- Name: idx_directed_event_catalysts_candidate_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_directed_event_catalysts_candidate_id ON public.directed_event_catalysts USING btree (candidate_id) WHERE (candidate_id IS NOT NULL);


--
-- Name: idx_directed_event_catalysts_created_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_directed_event_catalysts_created_at ON public.directed_event_catalysts USING btree (created_at DESC);


--
-- Name: idx_directed_event_catalysts_follow_up_required; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_directed_event_catalysts_follow_up_required ON public.directed_event_catalysts USING btree (follow_up_required) WHERE (follow_up_required = true);


--
-- Name: idx_directed_event_catalysts_parent_dec_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_directed_event_catalysts_parent_dec_id ON public.directed_event_catalysts USING btree (parent_dec_id) WHERE (parent_dec_id IS NOT NULL);


--
-- Name: idx_directed_event_catalysts_priority_status; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_directed_event_catalysts_priority_status ON public.directed_event_catalysts USING btree (priority, status);


--
-- Name: idx_directed_event_catalysts_result_evidence_gin; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_directed_event_catalysts_result_evidence_gin ON public.directed_event_catalysts USING gin (result_evidence_references);


--
-- Name: idx_directed_event_catalysts_result_source_references_gin; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_directed_event_catalysts_result_source_references_gin ON public.directed_event_catalysts USING gin (result_source_table_references);


--
-- Name: idx_directed_event_catalysts_run_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_directed_event_catalysts_run_id ON public.directed_event_catalysts USING btree (run_id);


--
-- Name: idx_directed_event_catalysts_scraper_request_gin; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_directed_event_catalysts_scraper_request_gin ON public.directed_event_catalysts USING gin (scraper_request);


--
-- Name: idx_directed_event_catalysts_target_entity; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_directed_event_catalysts_target_entity ON public.directed_event_catalysts USING btree (target_entity) WHERE (target_entity IS NOT NULL);


--
-- Name: idx_directed_event_catalysts_target_ticker; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_directed_event_catalysts_target_ticker ON public.directed_event_catalysts USING btree (target_ticker) WHERE (target_ticker IS NOT NULL);


--
-- Name: idx_fed_meta_cot_db_dec_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fed_meta_cot_db_dec_id ON public.fed_meta_cot_db USING btree (dec_id) WHERE (dec_id IS NOT NULL);


--
-- Name: idx_fed_meta_cot_db_fed_meta_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fed_meta_cot_db_fed_meta_id ON public.fed_meta_cot_db USING btree (fed_meta_id) WHERE (fed_meta_id IS NOT NULL);


--
-- Name: idx_fed_meta_cot_db_macro_direction; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fed_meta_cot_db_macro_direction ON public.fed_meta_cot_db USING btree (macro_direction) WHERE (macro_direction IS NOT NULL);


--
-- Name: idx_fed_meta_cot_db_market_code; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fed_meta_cot_db_market_code ON public.fed_meta_cot_db USING btree (market_code) WHERE (market_code IS NOT NULL);


--
-- Name: idx_fed_meta_cot_db_market_name; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fed_meta_cot_db_market_name ON public.fed_meta_cot_db USING btree (market_name);


--
-- Name: idx_fed_meta_cot_db_raw_payload_gin; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fed_meta_cot_db_raw_payload_gin ON public.fed_meta_cot_db USING gin (raw_payload);


--
-- Name: idx_fed_meta_cot_db_record_status; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fed_meta_cot_db_record_status ON public.fed_meta_cot_db USING btree (record_status);


--
-- Name: idx_fed_meta_cot_db_related_tickers_gin; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fed_meta_cot_db_related_tickers_gin ON public.fed_meta_cot_db USING gin (related_tickers);


--
-- Name: idx_fed_meta_cot_db_report_date; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fed_meta_cot_db_report_date ON public.fed_meta_cot_db USING btree (report_date DESC);


--
-- Name: idx_fed_meta_cot_db_run_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fed_meta_cot_db_run_id ON public.fed_meta_cot_db USING btree (run_id);


--
-- Name: idx_fed_meta_cot_db_scrape_origin; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fed_meta_cot_db_scrape_origin ON public.fed_meta_cot_db USING btree (scrape_origin);


--
-- Name: idx_fed_meta_cot_db_scraped_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fed_meta_cot_db_scraped_at ON public.fed_meta_cot_db USING btree (scraped_at DESC);


--
-- Name: idx_fed_meta_cot_db_sector_name; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fed_meta_cot_db_sector_name ON public.fed_meta_cot_db USING btree (sector_name) WHERE (sector_name IS NOT NULL);


--
-- Name: idx_fed_meta_cot_db_sector_theme_gin; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fed_meta_cot_db_sector_theme_gin ON public.fed_meta_cot_db USING gin (sector_theme);


--
-- Name: idx_fed_meta_cot_db_ticker; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fed_meta_cot_db_ticker ON public.fed_meta_cot_db USING btree (ticker) WHERE (ticker IS NOT NULL);


--
-- Name: idx_fed_meta_db_action_type; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fed_meta_db_action_type ON public.fed_meta_db USING btree (action_type) WHERE (action_type IS NOT NULL);


--
-- Name: idx_fed_meta_db_cik; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fed_meta_db_cik ON public.fed_meta_db USING btree (cik) WHERE (cik IS NOT NULL);


--
-- Name: idx_fed_meta_db_cot_market_name; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fed_meta_db_cot_market_name ON public.fed_meta_db USING btree (cot_market_name) WHERE (cot_market_name IS NOT NULL);


--
-- Name: idx_fed_meta_db_created_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fed_meta_db_created_at ON public.fed_meta_db USING btree (created_at DESC);


--
-- Name: idx_fed_meta_db_dec_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fed_meta_db_dec_id ON public.fed_meta_db USING btree (dec_id) WHERE (dec_id IS NOT NULL);


--
-- Name: idx_fed_meta_db_entity_name; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fed_meta_db_entity_name ON public.fed_meta_db USING btree (entity_name);


--
-- Name: idx_fed_meta_db_event_date; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fed_meta_db_event_date ON public.fed_meta_db USING btree (event_date DESC) WHERE (event_date IS NOT NULL);


--
-- Name: idx_fed_meta_db_government_agency; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fed_meta_db_government_agency ON public.fed_meta_db USING btree (government_agency) WHERE (government_agency IS NOT NULL);


--
-- Name: idx_fed_meta_db_raw_payload_gin; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fed_meta_db_raw_payload_gin ON public.fed_meta_db USING gin (raw_payload);


--
-- Name: idx_fed_meta_db_recipient_name; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fed_meta_db_recipient_name ON public.fed_meta_db USING btree (recipient_name) WHERE (recipient_name IS NOT NULL);


--
-- Name: idx_fed_meta_db_record_status; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fed_meta_db_record_status ON public.fed_meta_db USING btree (record_status);


--
-- Name: idx_fed_meta_db_related_tickers_gin; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fed_meta_db_related_tickers_gin ON public.fed_meta_db USING gin (related_tickers);


--
-- Name: idx_fed_meta_db_run_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fed_meta_db_run_id ON public.fed_meta_db USING btree (run_id);


--
-- Name: idx_fed_meta_db_scrape_origin; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fed_meta_db_scrape_origin ON public.fed_meta_db USING btree (scrape_origin);


--
-- Name: idx_fed_meta_db_sector_theme_gin; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fed_meta_db_sector_theme_gin ON public.fed_meta_db USING gin (sector_theme);


--
-- Name: idx_fed_meta_db_source_record_references_gin; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fed_meta_db_source_record_references_gin ON public.fed_meta_db USING gin (source_record_references);


--
-- Name: idx_fed_meta_db_source_type; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fed_meta_db_source_type ON public.fed_meta_db USING btree (source_type);


--
-- Name: idx_fed_meta_db_ticker; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fed_meta_db_ticker ON public.fed_meta_db USING btree (ticker) WHERE (ticker IS NOT NULL);


--
-- Name: idx_fed_meta_sec_db_cik; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fed_meta_sec_db_cik ON public.fed_meta_sec_db USING btree (cik);


--
-- Name: idx_fed_meta_sec_db_company_name; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fed_meta_sec_db_company_name ON public.fed_meta_sec_db USING btree (company_name) WHERE (company_name IS NOT NULL);


--
-- Name: idx_fed_meta_sec_db_dec_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fed_meta_sec_db_dec_id ON public.fed_meta_sec_db USING btree (dec_id) WHERE (dec_id IS NOT NULL);


--
-- Name: idx_fed_meta_sec_db_event_category; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fed_meta_sec_db_event_category ON public.fed_meta_sec_db USING btree (event_category) WHERE (event_category IS NOT NULL);


--
-- Name: idx_fed_meta_sec_db_fed_meta_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fed_meta_sec_db_fed_meta_id ON public.fed_meta_sec_db USING btree (fed_meta_id) WHERE (fed_meta_id IS NOT NULL);


--
-- Name: idx_fed_meta_sec_db_filing_date; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fed_meta_sec_db_filing_date ON public.fed_meta_sec_db USING btree (filing_date DESC);


--
-- Name: idx_fed_meta_sec_db_flag_tags_gin; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fed_meta_sec_db_flag_tags_gin ON public.fed_meta_sec_db USING gin (flag_tags);


--
-- Name: idx_fed_meta_sec_db_form_type; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fed_meta_sec_db_form_type ON public.fed_meta_sec_db USING btree (form_type);


--
-- Name: idx_fed_meta_sec_db_raw_payload_gin; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fed_meta_sec_db_raw_payload_gin ON public.fed_meta_sec_db USING gin (raw_payload);


--
-- Name: idx_fed_meta_sec_db_record_status; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fed_meta_sec_db_record_status ON public.fed_meta_sec_db USING btree (record_status);


--
-- Name: idx_fed_meta_sec_db_run_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fed_meta_sec_db_run_id ON public.fed_meta_sec_db USING btree (run_id);


--
-- Name: idx_fed_meta_sec_db_scrape_origin; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fed_meta_sec_db_scrape_origin ON public.fed_meta_sec_db USING btree (scrape_origin);


--
-- Name: idx_fed_meta_sec_db_scraped_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fed_meta_sec_db_scraped_at ON public.fed_meta_sec_db USING btree (scraped_at DESC);


--
-- Name: idx_fed_meta_sec_db_ticker; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fed_meta_sec_db_ticker ON public.fed_meta_sec_db USING btree (ticker) WHERE (ticker IS NOT NULL);


--
-- Name: idx_fed_meta_usas_db_action_date; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fed_meta_usas_db_action_date ON public.fed_meta_usas_db USING btree (action_date DESC) WHERE (action_date IS NOT NULL);


--
-- Name: idx_fed_meta_usas_db_award_id_fain; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fed_meta_usas_db_award_id_fain ON public.fed_meta_usas_db USING btree (award_id_fain);


--
-- Name: idx_fed_meta_usas_db_awarding_agency; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fed_meta_usas_db_awarding_agency ON public.fed_meta_usas_db USING btree (awarding_agency);


--
-- Name: idx_fed_meta_usas_db_dec_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fed_meta_usas_db_dec_id ON public.fed_meta_usas_db USING btree (dec_id) WHERE (dec_id IS NOT NULL);


--
-- Name: idx_fed_meta_usas_db_fed_meta_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fed_meta_usas_db_fed_meta_id ON public.fed_meta_usas_db USING btree (fed_meta_id) WHERE (fed_meta_id IS NOT NULL);


--
-- Name: idx_fed_meta_usas_db_obligation_date; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fed_meta_usas_db_obligation_date ON public.fed_meta_usas_db USING btree (obligation_date DESC) WHERE (obligation_date IS NOT NULL);


--
-- Name: idx_fed_meta_usas_db_parent_recipient_name; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fed_meta_usas_db_parent_recipient_name ON public.fed_meta_usas_db USING btree (parent_recipient_name) WHERE (parent_recipient_name IS NOT NULL);


--
-- Name: idx_fed_meta_usas_db_raw_payload_gin; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fed_meta_usas_db_raw_payload_gin ON public.fed_meta_usas_db USING gin (raw_payload);


--
-- Name: idx_fed_meta_usas_db_recipient_name; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fed_meta_usas_db_recipient_name ON public.fed_meta_usas_db USING btree (recipient_name);


--
-- Name: idx_fed_meta_usas_db_record_status; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fed_meta_usas_db_record_status ON public.fed_meta_usas_db USING btree (record_status);


--
-- Name: idx_fed_meta_usas_db_related_tickers_gin; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fed_meta_usas_db_related_tickers_gin ON public.fed_meta_usas_db USING gin (related_tickers);


--
-- Name: idx_fed_meta_usas_db_run_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fed_meta_usas_db_run_id ON public.fed_meta_usas_db USING btree (run_id);


--
-- Name: idx_fed_meta_usas_db_scrape_origin; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fed_meta_usas_db_scrape_origin ON public.fed_meta_usas_db USING btree (scrape_origin);


--
-- Name: idx_fed_meta_usas_db_scraped_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fed_meta_usas_db_scraped_at ON public.fed_meta_usas_db USING btree (scraped_at DESC);


--
-- Name: idx_fed_meta_usas_db_sector_theme_gin; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fed_meta_usas_db_sector_theme_gin ON public.fed_meta_usas_db USING gin (sector_theme);


--
-- Name: idx_fed_meta_usas_db_ticker; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fed_meta_usas_db_ticker ON public.fed_meta_usas_db USING btree (ticker) WHERE (ticker IS NOT NULL);


--
-- Name: idx_insider_meta_db_company_name; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_insider_meta_db_company_name ON public.insider_meta_db USING btree (company_name) WHERE (company_name IS NOT NULL);


--
-- Name: idx_insider_meta_db_connection_tags_gin; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_insider_meta_db_connection_tags_gin ON public.insider_meta_db USING gin (connection_tags);


--
-- Name: idx_insider_meta_db_dec_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_insider_meta_db_dec_id ON public.insider_meta_db USING btree (dec_id) WHERE (dec_id IS NOT NULL);


--
-- Name: idx_insider_meta_db_entity_name; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_insider_meta_db_entity_name ON public.insider_meta_db USING btree (entity_name) WHERE (entity_name IS NOT NULL);


--
-- Name: idx_insider_meta_db_event_category; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_insider_meta_db_event_category ON public.insider_meta_db USING btree (event_category);


--
-- Name: idx_insider_meta_db_filing_date; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_insider_meta_db_filing_date ON public.insider_meta_db USING btree (filing_date DESC) WHERE (filing_date IS NOT NULL);


--
-- Name: idx_insider_meta_db_filing_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_insider_meta_db_filing_id ON public.insider_meta_db USING btree (filing_id) WHERE (filing_id IS NOT NULL);


--
-- Name: idx_insider_meta_db_person_name; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_insider_meta_db_person_name ON public.insider_meta_db USING btree (person_name) WHERE (person_name IS NOT NULL);


--
-- Name: idx_insider_meta_db_raw_payload_gin; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_insider_meta_db_raw_payload_gin ON public.insider_meta_db USING gin (raw_payload);


--
-- Name: idx_insider_meta_db_record_status; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_insider_meta_db_record_status ON public.insider_meta_db USING btree (record_status);


--
-- Name: idx_insider_meta_db_related_entities_gin; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_insider_meta_db_related_entities_gin ON public.insider_meta_db USING gin (related_entities);


--
-- Name: idx_insider_meta_db_run_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_insider_meta_db_run_id ON public.insider_meta_db USING btree (run_id);


--
-- Name: idx_insider_meta_db_scrape_origin; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_insider_meta_db_scrape_origin ON public.insider_meta_db USING btree (scrape_origin);


--
-- Name: idx_insider_meta_db_scraped_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_insider_meta_db_scraped_at ON public.insider_meta_db USING btree (scraped_at DESC);


--
-- Name: idx_insider_meta_db_ticker; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_insider_meta_db_ticker ON public.insider_meta_db USING btree (ticker) WHERE (ticker IS NOT NULL);


--
-- Name: idx_insider_meta_db_transaction_date; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_insider_meta_db_transaction_date ON public.insider_meta_db USING btree (transaction_date DESC) WHERE (transaction_date IS NOT NULL);


--
-- Name: idx_insider_meta_db_transaction_type; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_insider_meta_db_transaction_type ON public.insider_meta_db USING btree (transaction_type) WHERE (transaction_type IS NOT NULL);


--
-- Name: idx_public_meta_db_attention_state; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_public_meta_db_attention_state ON public.public_meta_db USING btree (attention_state) WHERE (attention_state IS NOT NULL);


--
-- Name: idx_public_meta_db_dec_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_public_meta_db_dec_id ON public.public_meta_db USING btree (dec_id) WHERE (dec_id IS NOT NULL);


--
-- Name: idx_public_meta_db_entity_name; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_public_meta_db_entity_name ON public.public_meta_db USING btree (entity_name) WHERE (entity_name IS NOT NULL);


--
-- Name: idx_public_meta_db_narrative_theme_gin; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_public_meta_db_narrative_theme_gin ON public.public_meta_db USING gin (narrative_theme);


--
-- Name: idx_public_meta_db_platform; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_public_meta_db_platform ON public.public_meta_db USING btree (platform);


--
-- Name: idx_public_meta_db_platform_responses_gin; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_public_meta_db_platform_responses_gin ON public.public_meta_db USING gin (platform_responses);


--
-- Name: idx_public_meta_db_post_date; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_public_meta_db_post_date ON public.public_meta_db USING btree (post_date DESC) WHERE (post_date IS NOT NULL);


--
-- Name: idx_public_meta_db_raw_payload_gin; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_public_meta_db_raw_payload_gin ON public.public_meta_db USING gin (raw_payload);


--
-- Name: idx_public_meta_db_record_status; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_public_meta_db_record_status ON public.public_meta_db USING btree (record_status);


--
-- Name: idx_public_meta_db_run_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_public_meta_db_run_id ON public.public_meta_db USING btree (run_id);


--
-- Name: idx_public_meta_db_scrape_origin; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_public_meta_db_scrape_origin ON public.public_meta_db USING btree (scrape_origin);


--
-- Name: idx_public_meta_db_scraped_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_public_meta_db_scraped_at ON public.public_meta_db USING btree (scraped_at DESC);


--
-- Name: idx_public_meta_db_sector_theme_gin; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_public_meta_db_sector_theme_gin ON public.public_meta_db USING gin (sector_theme);


--
-- Name: idx_public_meta_db_sentiment; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_public_meta_db_sentiment ON public.public_meta_db USING btree (public_sentiment_direction) WHERE (public_sentiment_direction IS NOT NULL);


--
-- Name: idx_public_meta_db_source_type; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_public_meta_db_source_type ON public.public_meta_db USING btree (source_type);


--
-- Name: idx_public_meta_db_ticker; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_public_meta_db_ticker ON public.public_meta_db USING btree (ticker) WHERE (ticker IS NOT NULL);


--
-- Name: idx_runs_last_activity_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_runs_last_activity_at ON public.runs USING btree (last_activity_at DESC);


--
-- Name: idx_runs_report_coverage_status; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_runs_report_coverage_status ON public.runs USING btree (report_coverage_status);


--
-- Name: idx_runs_started_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_runs_started_at ON public.runs USING btree (started_at DESC);


--
-- Name: idx_runs_status; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_runs_status ON public.runs USING btree (status);


--
-- Name: idx_shared_brain_active_validity; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_shared_brain_active_validity ON public.shared_brain USING btree (status, valid_from DESC) WHERE ((status)::text = 'ACTIVE'::text);


--
-- Name: idx_shared_brain_brain_type; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_shared_brain_brain_type ON public.shared_brain USING btree (brain_type);


--
-- Name: idx_shared_brain_evidence_references_gin; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_shared_brain_evidence_references_gin ON public.shared_brain USING gin (evidence_references);


--
-- Name: idx_shared_brain_expires_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_shared_brain_expires_at ON public.shared_brain USING btree (expires_at) WHERE (expires_at IS NOT NULL);


--
-- Name: idx_shared_brain_related_dec_ids_gin; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_shared_brain_related_dec_ids_gin ON public.shared_brain USING gin (related_dec_ids);


--
-- Name: idx_shared_brain_related_entities_gin; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_shared_brain_related_entities_gin ON public.shared_brain USING gin (related_entities);


--
-- Name: idx_shared_brain_related_sectors_gin; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_shared_brain_related_sectors_gin ON public.shared_brain USING gin (related_sectors);


--
-- Name: idx_shared_brain_related_tickers_gin; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_shared_brain_related_tickers_gin ON public.shared_brain USING gin (related_tickers);


--
-- Name: idx_shared_brain_run_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_shared_brain_run_id ON public.shared_brain USING btree (run_id);


--
-- Name: idx_shared_brain_source_ai; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_shared_brain_source_ai ON public.shared_brain USING btree (source_ai);


--
-- Name: idx_shared_brain_source_table_references_gin; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_shared_brain_source_table_references_gin ON public.shared_brain USING gin (source_table_references);


--
-- Name: idx_shared_brain_status; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_shared_brain_status ON public.shared_brain USING btree (status);


--
-- Name: idx_timely_meta_db_dec_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_timely_meta_db_dec_id ON public.timely_meta_db USING btree (dec_id) WHERE (dec_id IS NOT NULL);


--
-- Name: idx_timely_meta_db_entity_name; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_timely_meta_db_entity_name ON public.timely_meta_db USING btree (entity_name);


--
-- Name: idx_timely_meta_db_event_date; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_timely_meta_db_event_date ON public.timely_meta_db USING btree (event_date) WHERE (event_date IS NOT NULL);


--
-- Name: idx_timely_meta_db_event_date_status; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_timely_meta_db_event_date_status ON public.timely_meta_db USING btree (event_date_status);


--
-- Name: idx_timely_meta_db_event_type; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_timely_meta_db_event_type ON public.timely_meta_db USING btree (event_type);


--
-- Name: idx_timely_meta_db_raw_payload_gin; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_timely_meta_db_raw_payload_gin ON public.timely_meta_db USING gin (raw_payload);


--
-- Name: idx_timely_meta_db_record_status; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_timely_meta_db_record_status ON public.timely_meta_db USING btree (record_status);


--
-- Name: idx_timely_meta_db_related_tickers_gin; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_timely_meta_db_related_tickers_gin ON public.timely_meta_db USING gin (related_tickers);


--
-- Name: idx_timely_meta_db_run_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_timely_meta_db_run_id ON public.timely_meta_db USING btree (run_id);


--
-- Name: idx_timely_meta_db_scrape_origin; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_timely_meta_db_scrape_origin ON public.timely_meta_db USING btree (scrape_origin);


--
-- Name: idx_timely_meta_db_scraped_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_timely_meta_db_scraped_at ON public.timely_meta_db USING btree (scraped_at DESC);


--
-- Name: idx_timely_meta_db_sector_theme_gin; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_timely_meta_db_sector_theme_gin ON public.timely_meta_db USING gin (sector_theme);


--
-- Name: idx_timely_meta_db_ticker; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_timely_meta_db_ticker ON public.timely_meta_db USING btree (ticker) WHERE (ticker IS NOT NULL);


--
-- Name: idx_timely_meta_db_timely_direction; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_timely_meta_db_timely_direction ON public.timely_meta_db USING btree (timely_direction) WHERE (timely_direction IS NOT NULL);


--
-- Name: idx_workflow_events_actor; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_workflow_events_actor ON public.workflow_events USING btree (actor_type, actor_name) WHERE (actor_name IS NOT NULL);


--
-- Name: idx_workflow_events_entity; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_workflow_events_entity ON public.workflow_events USING btree (entity_type, entity_id) WHERE (entity_id IS NOT NULL);


--
-- Name: idx_workflow_events_event_type; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_workflow_events_event_type ON public.workflow_events USING btree (event_type);


--
-- Name: idx_workflow_events_failed; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_workflow_events_failed ON public.workflow_events USING btree (run_id, created_at DESC) WHERE ((event_status)::text = 'FAILED'::text);


--
-- Name: idx_workflow_events_payload_gin; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_workflow_events_payload_gin ON public.workflow_events USING gin (event_payload);


--
-- Name: idx_workflow_events_run_created_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_workflow_events_run_created_at ON public.workflow_events USING btree (run_id, created_at DESC);


--
-- Name: uq_candidacy_slate_run_ticker; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX uq_candidacy_slate_run_ticker ON public.candidacy_slate USING btree (run_id, upper((ticker)::text)) WHERE (ticker IS NOT NULL);


--
-- Name: uq_candidacy_slate_run_unresolved_entity; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX uq_candidacy_slate_run_unresolved_entity ON public.candidacy_slate USING btree (run_id, lower((entity_name)::text)) WHERE ((ticker IS NULL) AND (entity_name IS NOT NULL));


--
-- Name: uq_fed_meta_usas_db_award_action; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX uq_fed_meta_usas_db_award_action ON public.fed_meta_usas_db USING btree (award_id_fain, action_id) WHERE (action_id IS NOT NULL);


--
-- Name: uq_fed_meta_usas_db_source_external_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX uq_fed_meta_usas_db_source_external_id ON public.fed_meta_usas_db USING btree (source_external_id) WHERE (source_external_id IS NOT NULL);


--
-- Name: candidacy_slate trg_candidacy_slate_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_candidacy_slate_updated_at BEFORE UPDATE ON public.candidacy_slate FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: directed_event_catalysts trg_directed_event_catalysts_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_directed_event_catalysts_updated_at BEFORE UPDATE ON public.directed_event_catalysts FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: fed_meta_cot_db trg_fed_meta_cot_db_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_fed_meta_cot_db_updated_at BEFORE UPDATE ON public.fed_meta_cot_db FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: fed_meta_db trg_fed_meta_db_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_fed_meta_db_updated_at BEFORE UPDATE ON public.fed_meta_db FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: fed_meta_sec_db trg_fed_meta_sec_db_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_fed_meta_sec_db_updated_at BEFORE UPDATE ON public.fed_meta_sec_db FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: fed_meta_usas_db trg_fed_meta_usas_db_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_fed_meta_usas_db_updated_at BEFORE UPDATE ON public.fed_meta_usas_db FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: insider_meta_db trg_insider_meta_db_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_insider_meta_db_updated_at BEFORE UPDATE ON public.insider_meta_db FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: public_meta_db trg_public_meta_db_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_public_meta_db_updated_at BEFORE UPDATE ON public.public_meta_db FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: runs trg_runs_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_runs_updated_at BEFORE UPDATE ON public.runs FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: shared_brain trg_shared_brain_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_shared_brain_updated_at BEFORE UPDATE ON public.shared_brain FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: timely_meta_db trg_timely_meta_db_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_timely_meta_db_updated_at BEFORE UPDATE ON public.timely_meta_db FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: candidacy_slate candidacy_slate_run_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.candidacy_slate
    ADD CONSTRAINT candidacy_slate_run_id_fkey FOREIGN KEY (run_id) REFERENCES public.runs(run_id) ON DELETE RESTRICT;


--
-- Name: directed_event_catalysts directed_event_catalysts_candidate_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.directed_event_catalysts
    ADD CONSTRAINT directed_event_catalysts_candidate_id_fkey FOREIGN KEY (candidate_id) REFERENCES public.candidacy_slate(id) ON DELETE SET NULL;


--
-- Name: directed_event_catalysts directed_event_catalysts_parent_dec_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.directed_event_catalysts
    ADD CONSTRAINT directed_event_catalysts_parent_dec_id_fkey FOREIGN KEY (parent_dec_id) REFERENCES public.directed_event_catalysts(dec_id) ON DELETE SET NULL;


--
-- Name: directed_event_catalysts directed_event_catalysts_run_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.directed_event_catalysts
    ADD CONSTRAINT directed_event_catalysts_run_id_fkey FOREIGN KEY (run_id) REFERENCES public.runs(run_id) ON DELETE RESTRICT;


--
-- Name: fed_meta_cot_db fed_meta_cot_db_dec_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.fed_meta_cot_db
    ADD CONSTRAINT fed_meta_cot_db_dec_id_fkey FOREIGN KEY (dec_id) REFERENCES public.directed_event_catalysts(dec_id) ON DELETE RESTRICT;


--
-- Name: fed_meta_cot_db fed_meta_cot_db_fed_meta_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.fed_meta_cot_db
    ADD CONSTRAINT fed_meta_cot_db_fed_meta_id_fkey FOREIGN KEY (fed_meta_id) REFERENCES public.fed_meta_db(id) ON DELETE SET NULL;


--
-- Name: fed_meta_cot_db fed_meta_cot_db_run_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.fed_meta_cot_db
    ADD CONSTRAINT fed_meta_cot_db_run_id_fkey FOREIGN KEY (run_id) REFERENCES public.runs(run_id) ON DELETE RESTRICT;


--
-- Name: fed_meta_db fed_meta_db_dec_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.fed_meta_db
    ADD CONSTRAINT fed_meta_db_dec_id_fkey FOREIGN KEY (dec_id) REFERENCES public.directed_event_catalysts(dec_id) ON DELETE RESTRICT;


--
-- Name: fed_meta_db fed_meta_db_run_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.fed_meta_db
    ADD CONSTRAINT fed_meta_db_run_id_fkey FOREIGN KEY (run_id) REFERENCES public.runs(run_id) ON DELETE RESTRICT;


--
-- Name: fed_meta_sec_db fed_meta_sec_db_dec_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.fed_meta_sec_db
    ADD CONSTRAINT fed_meta_sec_db_dec_id_fkey FOREIGN KEY (dec_id) REFERENCES public.directed_event_catalysts(dec_id) ON DELETE RESTRICT;


--
-- Name: fed_meta_sec_db fed_meta_sec_db_fed_meta_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.fed_meta_sec_db
    ADD CONSTRAINT fed_meta_sec_db_fed_meta_id_fkey FOREIGN KEY (fed_meta_id) REFERENCES public.fed_meta_db(id) ON DELETE SET NULL;


--
-- Name: fed_meta_sec_db fed_meta_sec_db_run_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.fed_meta_sec_db
    ADD CONSTRAINT fed_meta_sec_db_run_id_fkey FOREIGN KEY (run_id) REFERENCES public.runs(run_id) ON DELETE RESTRICT;


--
-- Name: fed_meta_usas_db fed_meta_usas_db_dec_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.fed_meta_usas_db
    ADD CONSTRAINT fed_meta_usas_db_dec_id_fkey FOREIGN KEY (dec_id) REFERENCES public.directed_event_catalysts(dec_id) ON DELETE RESTRICT;


--
-- Name: fed_meta_usas_db fed_meta_usas_db_fed_meta_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.fed_meta_usas_db
    ADD CONSTRAINT fed_meta_usas_db_fed_meta_id_fkey FOREIGN KEY (fed_meta_id) REFERENCES public.fed_meta_db(id) ON DELETE SET NULL;


--
-- Name: fed_meta_usas_db fed_meta_usas_db_run_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.fed_meta_usas_db
    ADD CONSTRAINT fed_meta_usas_db_run_id_fkey FOREIGN KEY (run_id) REFERENCES public.runs(run_id) ON DELETE RESTRICT;


--
-- Name: insider_meta_db insider_meta_db_dec_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.insider_meta_db
    ADD CONSTRAINT insider_meta_db_dec_id_fkey FOREIGN KEY (dec_id) REFERENCES public.directed_event_catalysts(dec_id) ON DELETE RESTRICT;


--
-- Name: insider_meta_db insider_meta_db_run_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.insider_meta_db
    ADD CONSTRAINT insider_meta_db_run_id_fkey FOREIGN KEY (run_id) REFERENCES public.runs(run_id) ON DELETE RESTRICT;


--
-- Name: public_meta_db public_meta_db_dec_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.public_meta_db
    ADD CONSTRAINT public_meta_db_dec_id_fkey FOREIGN KEY (dec_id) REFERENCES public.directed_event_catalysts(dec_id) ON DELETE RESTRICT;


--
-- Name: public_meta_db public_meta_db_run_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.public_meta_db
    ADD CONSTRAINT public_meta_db_run_id_fkey FOREIGN KEY (run_id) REFERENCES public.runs(run_id) ON DELETE RESTRICT;


--
-- Name: shared_brain shared_brain_run_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.shared_brain
    ADD CONSTRAINT shared_brain_run_id_fkey FOREIGN KEY (run_id) REFERENCES public.runs(run_id) ON DELETE RESTRICT;


--
-- Name: timely_meta_db timely_meta_db_dec_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.timely_meta_db
    ADD CONSTRAINT timely_meta_db_dec_id_fkey FOREIGN KEY (dec_id) REFERENCES public.directed_event_catalysts(dec_id) ON DELETE RESTRICT;


--
-- Name: timely_meta_db timely_meta_db_run_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.timely_meta_db
    ADD CONSTRAINT timely_meta_db_run_id_fkey FOREIGN KEY (run_id) REFERENCES public.runs(run_id) ON DELETE RESTRICT;


--
-- Name: workflow_events workflow_events_run_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.workflow_events
    ADD CONSTRAINT workflow_events_run_id_fkey FOREIGN KEY (run_id) REFERENCES public.runs(run_id) ON DELETE RESTRICT;


--
-- PostgreSQL database dump complete
--

\unrestrict HG4oZyhA7ktblzGUutSF54dzVpXO8s0D4L3Wg8LonLbAIJZTwdIjKp4wfR3hzLG

