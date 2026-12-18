/**
*Copyright 2026 Lawrence Newcombe
*
*Permission is hereby granted, free of charge, to any person obtaining a copy
*of this software and associated documentation files (the "Software"), to deal
*in the Software without restriction, including without limitation the rights
*to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies
*of the Software, and to permit persons to whom the Software is furnished to do
*so, subject to the following conditions:
*
*The above copyright notice and this permission notice shall be included in all
*copies or substantial portions of the Software.
*
*THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
*IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS
*FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR
*COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER
*IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN
*CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
**/

// Executes queries without record sharing, for sharing calculation only.
//
// FormulaShare calculates which shares a record should have. To do this correctly it must see
// every record in scope, plus the existing share rows for those records, regardless of whether
// the user whose change triggered the calculation can see them. Running these queries with
// sharing silently drops records the running user can't see, so their sharing is never applied
// or removed.
//
// Record sharing in Apex is controlled by the sharing keyword of the class executing the query
// (WITH SYSTEM_MODE bypasses object and field permissions but not record sharing), so these
// queries are executed here rather than in the calling classes.
//
// Use ONLY for background sharing-calculation queries whose results are used to build share
// records and are never returned to the user. Queries run in system mode: callers using
// query() / getQueryLocator() must include WITH SYSTEM_MODE in the SOQL (fflib selectors
// constructed with DataAccess.SYSTEM_MODE do this); queryWithBinds() applies it directly.
public without sharing class FormulaShareWithoutSharingQuery {

    public static List<SObject> query(String soql) {
        return Database.query(soql);
    }

    public static List<SObject> queryWithBinds(String soql, Map<String,Object> bindMap) {
        return Database.queryWithBinds(soql, bindMap, AccessLevel.SYSTEM_MODE);
    }

    public static Database.QueryLocator getQueryLocator(String soql) {
        return Database.getQueryLocator(soql);
    }
}
